import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../annotation/plot_annotation.dart';
import '../config/axis_style.dart';
import '../config/plot_grid.dart';
import '../config/plot_interaction.dart';
import '../config/secondary_axis_spec.dart';
import '../config/scale_spec.dart';
import '../config/viewport_spec.dart' as vp;
import '../l10n/plot_localizations.dart';
import '../rendering/resolved_config.dart';
import '../rendering/painters/paint_pass.dart';
import '../rendering/plot_render_context.dart';
import '../rendering/plot_renderers_lookup.dart';
import '../frame/plot_frame.dart';
import '../series/plot_parameters.dart';
import '../sampling/auto_fit/aspect_policy.dart';
import '../sampling/plot_sampler.dart';
import '../series/plot_spec.dart';
import '../sampling/sync_expression_sampler.dart';
import '../series/plot_series.dart';
import '../rendering/pan_zoom.dart';
import '../style/plot_theme.dart';
import 'latest_sample_dispatcher.dart';
import 'plot_box.dart';
import 'widget_scoped_sampler.dart';
import 'overlays/expression_legend.dart';
import 'overlays/latex_annotation_layer.dart';
import 'overlays/positioned_overlay.dart';
import 'overlays/text_series_widget_layer.dart';
import 'plot_sampling_indicator.dart';
import 'plot_speech.dart';
import 'static_canvas_layer.dart';
import '../config/plot_chrome_config.dart';
import '../rendering/interfaces/plot_renderers.dart';

/// A completely static, non-interactive version of [Plot].
///
/// This widget has no interactive viewport or animation state. It keeps only
/// the latest sampled frame and paints the shared static canvas layers
/// directly. This is optimized for thumbnails, lists, or static reports.
///
/// **Note:** `StaticPlot` does not propagate `selectedSeries` to the
/// painter. The selection-highlight dimming and the
/// `selectedSeries` overlay are interactive-only state on
/// `PlotController` and do not propagate here. To capture a
/// specific selection, pass a filtered `spec` (excluding the
/// non-selected series) and re-render.
///
/// When [theme] is `null`, the style is derived from the ambient
/// [ThemeData] via [PlotTheme.fromThemeData] — same fallback as [Plot].
/// Callers that want a fixed appearance regardless of theme must
/// pass [theme] explicitly.
class StaticPlot extends StatefulWidget {
  /// The plot specification describing the series to render.
  final PlotSpec spec;

  /// Optional initial viewport in data coordinates; defaults to autofit.
  final vp.ViewportSpec? viewport;

  /// Configuration for the grid lines.
  final PlotGrid grid;

  /// Configuration for the primary x-axis.
  final AxisStyle xAxis;

  /// Configuration for the primary y-axis.
  final AxisStyle yAxis;

  /// Optional configuration for a secondary y-axis on the right edge.
  final SecondaryAxisSpec? rightYAxis;

  /// Static annotations overlaid on the plot (points, lines, text).
  final List<PlotAnnotation> annotations;

  /// Renders every [LatexAnnotation] found in [annotations]. Without a
  /// builder those annotations draw nothing (fail soft).
  final LatexBuilder? latexBuilder;

  /// Optional builder that replaces the default `Text(series.label)` in the
  /// legend.
  final LegendLabelBuilder? legendLabelBuilder;

  /// Host-supplied renderer for [TextSeries] that set
  /// `widgetOverlay: true`. Invoked once per opted-in series per
  /// rebuild by [TextSeriesWidgetLayer]; when `null`, opted-in series
  /// have no widget output (the canvas path is still skipped). Same
  /// host-glue shape as [latexBuilder], which keeps Flutter widget
  /// construction out of the data layer.
  final TextSeriesBuilder? textSeriesBuilder;

  /// Per-axis scale overrides; `null` means use the default linear scale.
  final ScaleSpec? scale;

  /// Parameter values injected into expression-backed series while sampling.
  ///
  /// Keeping this input on [StaticPlot] makes static and interactive plots
  /// observe the same expression state.
  final PlotParameters parameters;

  /// Chrome styling configuration; defaults to [PlotChromeConfig.standard].
  final PlotChromeConfig chromeConfig;

  /// Per-plot renderer overrides: series, annotations and the grid / axes /
  /// label chrome passes.
  final PlotRenderers renderers;

  /// Optional fixed style; `null` means derive from the ambient [ThemeData].
  final PlotTheme? theme;

  /// Sampler used to produce [PlotFrame]s from [spec].
  final PlotSampler sampler;

  static final PlotSampler _defaultSampler = WidgetScopedSampler.instance;

  /// Creates a static, non-interactive plot rendering [spec].
  StaticPlot({
    super.key,
    required this.spec,
    this.viewport,
    this.grid = const CartesianGrid(),
    this.xAxis = const AxisStyle(),
    this.yAxis = const AxisStyle(),
    this.rightYAxis,
    this.annotations = const [],
    this.latexBuilder,
    this.legendLabelBuilder,
    this.textSeriesBuilder,
    this.scale,
    this.theme,
    this.parameters = PlotParameters.empty,
    PlotSampler? sampler,
    this.chromeConfig = PlotChromeConfig.standard,
    this.renderers = const PlotRenderers.empty(),
  }) : sampler = sampler ?? _defaultSampler;

  @override
  State<StaticPlot> createState() => _StaticPlotState();
}

class _StaticPlotState extends State<StaticPlot> {
  Object? _signature;
  late final LatestSampleDispatcher _sampleDispatcher;

  /// Sampler owned by this state when the widget declared none, so caches
  /// are per plot rather than shared across every default plot.
  SyncExpressionSampler? _ownedSampler;
  PlotSampler get _sampler => WidgetScopedSampler.resolve(
    widget.sampler,
    () => _ownedSampler ??= SyncExpressionSampler(),
  );
  int _revisionCounter = 0;
  PlotFrame? _lastValidFrame;
  PlotSamplingPhase _samplingPhase = PlotSamplingPhase.settled;
  Timer? _samplingSettleTimer;

  /// Returns a monotonically increasing revision integer for the
  /// next [PlotFrame]. Each call bumps the counter so consumers
  /// can detect re-samples without relying on object identity.
  int _nextRevision() => ++_revisionCounter;

  @override
  void initState() {
    super.initState();
    assert(debugCheckUniquePlotIds(widget.spec));
    _sampleDispatcher = LatestSampleDispatcher(
      onFrame: _onSampleFrame,
      onError: _onSampleError,
      onContractViolation: _onSampleContractViolation,
    );
    if (widget.sampler is Listenable) {
      (widget.sampler as Listenable).addListener(_onSamplerChanged);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Re-resolve when the ambient theme changes so the plot tracks
    // the user's theme toggle.
    if (widget.theme == null && _lastValidFrame != null) _signature = null;
  }

  @override
  void didUpdateWidget(covariant StaticPlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(
      widget.spec == oldWidget.spec || debugCheckUniquePlotIds(widget.spec),
    );
    if (!identical(widget.sampler, oldWidget.sampler)) {
      if (oldWidget.sampler is Listenable) {
        (oldWidget.sampler as Listenable).removeListener(_onSamplerChanged);
      }
      if (widget.sampler is Listenable) {
        (widget.sampler as Listenable).addListener(_onSamplerChanged);
      }
      _sampleDispatcher.invalidate();
      _signature = null;
    }
    if (widget.parameters != oldWidget.parameters) {
      _beginInteractiveSampling();
    }
  }

  @override
  void dispose() {
    if (widget.sampler is Listenable) {
      (widget.sampler as Listenable).removeListener(_onSamplerChanged);
    }
    _samplingSettleTimer?.cancel();
    _sampleDispatcher.dispose();
    super.dispose();
  }

  void _onSamplerChanged() {
    if (!mounted) return;
    _sampleDispatcher.invalidate();
    setState(() => _signature = null);
  }

  void _beginInteractiveSampling() {
    _samplingPhase = PlotSamplingPhase.interactive;
    _samplingSettleTimer?.cancel();
    _samplingSettleTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      setState(() {
        _samplingPhase = PlotSamplingPhase.settled;
        _signature = null;
      });
    });
  }

  /// Twin: `PlotState._dispatchSample` in `plot.dart` shares this
  /// signature/in-build protocol, deliberately NOT extracted — the
  /// interactive lifecycle there (gesture-phase sampling,
  /// selection-aware signatures, autofit refits) differs from this
  /// static one-shot path. Keep the two in sync when changing the
  /// shared protocol (signature shape, `dispatchedInBuild` use).
  void _dispatchSample(
    ResolvedConfig config,
    Size canvasSize, {
    required bool inBuild,
  }) {
    final signature = (
      widget.spec,
      config,
      canvasSize,
      widget.parameters,
      // Sampler identity changes explicitly invalidate the generation.
      _sampleDispatcher.generation,
      _samplingPhase,
    );
    if (_signature == signature) return;
    _signature = signature;
    final requestRevision = _nextRevision();
    _sampleDispatcher.submit(
      sampler: _sampler,
      request: PlotSampleRequest(
        spec: widget.spec,
        config: config,
        panZoom: const PanZoom(),
        size: canvasSize,
        parameters: widget.parameters,
        revision: requestRevision,
        phase: _samplingPhase,
      ),
      dispatchedInBuild: inBuild,
    );
  }

  void _onSampleFrame(
    PlotFrame frame, {
    required bool synchronous,
    required bool dispatchedInBuild,
  }) {
    if (!mounted) return;
    if (synchronous && dispatchedInBuild) {
      _lastValidFrame = frame;
    } else {
      setState(() => _lastValidFrame = frame);
    }
  }

  void _onSampleError(
    Object error,
    StackTrace stackTrace, {
    required bool dispatchedInBuild,
  }) {
    if (!mounted) return;
    void apply() {
      _lastValidFrame ??= PlotFrame(
        series: const [],
        revision: _revisionCounter,
        status: PlotSampleStatus.error,
        diagnostic: PlotFrameDiagnostic(
          cause: PlotFrameFailureCause.samplerThrew,
          message: error.toString(),
          error: error,
          stackTrace: stackTrace,
        ),
      );
    }

    if (dispatchedInBuild) {
      apply();
    } else {
      setState(apply);
    }
  }

  void _onSampleContractViolation(PlotSampleRequest request, PlotFrame frame) {
    assert(() {
      debugPrint(
        'StaticPlot ignored stale frame: expected revision '
        '${request.revision}, received ${frame.revision}',
      );
      return true;
    }());
  }

  @override
  Widget build(BuildContext context) {
    final app = Theme.of(context);
    final style = widget.theme?.withFontOf(app) ?? PlotTheme.fromThemeData(app);
    final baseConfig = ResolvedConfig(
      viewport: settledViewport(widget.viewport, widget.spec.series),
      interaction: PlotInteraction.none,
      grid: widget.grid,
      xAxis: widget.xAxis,
      yAxis: widget.yAxis,
      rightYAxis: widget.rightYAxis,
      annotations: widget.annotations,
      scale: widget.scale ?? const ScaleSpec(),
      theme: style,
      title: widget.spec.title,
      chromeConfig: widget.chromeConfig,
      renderers: widget.renderers,
      textScaler: canvasTextScalerOf(context),
      boldText: MediaQuery.boldTextOf(context),
      localizations: PlotLocalizations.of(context),
    );
    return PlotBox(
      builder: (context, canvasSize) {
        if (canvasSize.width <= 0 || canvasSize.height <= 0) {
          return const SizedBox.expand();
        }
        _dispatchSample(baseConfig, canvasSize, inBuild: true);
        final frame =
            _lastValidFrame ?? const PlotFrame(series: [], revision: 0);
        // When the sampler computes an autofit viewport, apply it to the
        // painter configuration while retaining the caller's base bounds.
        final effectiveConfig = frame.fittedViewport != null
            ? baseConfig.copyWith(viewport: frame.fittedViewport)
            : baseConfig;
        const viewport = PanZoom();
        final clamped = PanZoom.clamp(viewport, effectiveConfig);
        final ctx = PlotRenderContext(effectiveConfig, clamped, canvasSize);

        final widgetTextSeries = <TextSeries>[
          for (final s in widget.spec.series)
            if (s is TextSeries && s.widgetOverlay && s.visible) s,
        ];
        final textSeriesBuilder = widget.textSeriesBuilder;

        final hasBackdrop = effectiveConfig.renderers.hasBackdrop(frame);
        ChromeCanvasLayer chrome(PaintPass pass) => ChromeCanvasLayer(
          config: effectiveConfig,
          panZoom: clamped,
          ctx: ctx,
          pass: pass,
        );
        StaticSeriesCanvas series(PaintPass pass) => StaticSeriesCanvas(
          frame: frame,
          config: effectiveConfig,
          panZoom: clamped,
          ctx: ctx,
          pass: pass,
          child: const SizedBox.expand(),
        );

        final speech = PlotSpeech(context, ctx);
        return PlotOverlayBase(
          theme: style,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Semantics(
                container: true,
                image: true,
                label: speech.label,
                value: speech.value(frame: frame),
                excludeSemantics: true,
                child: RepaintBoundary(
                  child: chrome(hasBackdrop ? PaintPass.ground : PaintPass.all),
                ),
              ),
              if (hasBackdrop) ...[
                RepaintBoundary(child: series(PaintPass.ground)),
                RepaintBoundary(child: chrome(PaintPass.front)),
              ],
              RepaintBoundary(
                child: series(hasBackdrop ? PaintPass.front : PaintPass.all),
              ),
              if (widget.latexBuilder != null &&
                  effectiveConfig.annotations.any((a) => a is LatexAnnotation))
                RepaintBoundary(
                  child: LatexAnnotationLayer(
                    annotations: effectiveConfig.annotations,
                    ctx: ctx,
                    builder: widget.latexBuilder,
                  ),
                ),
              if (textSeriesBuilder != null && widgetTextSeries.isNotEmpty)
                RepaintBoundary(
                  child: TextSeriesWidgetLayer(
                    widgetSeries: widgetTextSeries,
                    frame: frame,
                    ctx: ctx,
                    builder: textSeriesBuilder,
                  ),
                ),
              PositionedOverlay(
                position: effectiveConfig.theme.legend.position,
                inset: effectiveConfig.padding,
                child: ExpressionLegend(
                  config: effectiveConfig,
                  series: widget.spec.series,
                  nonSelectedAlpha: 1.0,
                  frame: frame,
                  labelBuilder: widget.legendLabelBuilder,
                ),
              ),
              if (_lastValidFrame == null) const PlotSamplingIndicator(),
            ],
          ),
        );
      },
    );
  }
}
