// The interactive Plot widget facade. Part of the plot.dart library.
part of 'plot.dart';

/// An interactive 2D plot widget.
///
/// `Plot` is the main entry point of the package. It asks a [PlotSampler]
/// to produce a [PlotFrame] from a [PlotSpec], then renders that sampled
/// frame into a [Canvas] inside a Flutter widget tree,
/// and adds pan, zoom, snap-to-curve, crosshair, optional
/// keyboard shortcuts, and an optional fullscreen button.
///
/// To observe or drive the plot from code, use a [PlotController]. It also
/// makes pictures of the plot: see [PlotController.toImage] and
/// [PlotController.toPng].
///
/// Example:
///
/// ```dart
/// Plot(
///   spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
///   viewport: ViewportSpec(xMin: -pi, xMax: pi, yMin: -1, yMax: 1),
/// )
/// ```
class Plot extends StatefulWidget {
  /// The plot intent to sample and draw. All series share the same viewport and
  /// coordinate system unless their `yAxis` is [YAxisSide.right],
  /// in which case they use [rightYAxis] for scaling.
  final PlotSpec spec;

  /// The part of the plane that is shown, in the units of the axes. Bounds that
  /// you leave out fit the series, and are -10 to 10 when there is nothing to fit.
  final vp.ViewportSpec? viewport;

  /// Toggles for pan/zoom/snap/keyboard/scroll behaviors. See
  /// [PlotInteraction].
  final PlotInteraction? interaction;

  /// Grid configuration. Defaults to a standard cartesian grid.
  final PlotGrid grid;

  /// X-axis appearance.
  final AxisStyle xAxis;

  /// Y-axis appearance (left side).
  final AxisStyle yAxis;

  /// Optional secondary Y-axis. Series with
  /// [PlotSeries.yAxis] = [YAxisSide.right] scale against this
  /// axis instead of the left one.
  final SecondaryAxisSpec? rightYAxis;

  /// Static decorations (lines, points, labels, bands) drawn on
  /// top of the series.
  final List<PlotAnnotation> annotations;

  /// The chrome styling config. Defaults to [PlotChromeConfig.standard].
  final PlotChromeConfig chromeConfig;

  /// Per-plot renderer overrides: series, annotations and the grid / axes /
  /// label chrome passes.
  final PlotRenderers renderers;

  /// Renderer invoked for every [LatexAnnotation] in [annotations]. The
  /// plot calls it once per annotation per rebuild; pan/zoom re-maps the
  /// world position to screen pixels on every frame. A typical
  /// implementation returns `Math.tex` of `flutter_math_fork`. If [annotations]
  /// holds a [LatexAnnotation] but this is `null`, it is silently dropped
  /// (fail soft).
  final LatexBuilder? latexBuilder;

  /// Renderer invoked for every series label in the legend. The
  /// legend calls it instead of `Text(series.label)` when non-null
  /// — same host-glue pattern as [latexBuilder], so the legend
  /// can render LaTeX (or any other widget) without plotter
  /// taking a hard dep on a TeX package. When `null`, the legend
  /// uses the default `Text` widget.
  final LegendLabelBuilder? legendLabelBuilder;

  /// Host-supplied renderer for [TextSeries] that set
  /// `widgetOverlay: true`. Invoked once per opted-in series per
  /// rebuild by [TextSeriesWidgetLayer]; when `null`, opted-in series
  /// have no widget output (the canvas path is still skipped). Same
  /// host-glue shape as [latexBuilder], which keeps Flutter widget
  /// construction out of the data layer.
  final TextSeriesBuilder? textSeriesBuilder;

  /// Called while the user drags an [ImageSeries] with `interactive: true`.
  /// Receives the dragged series and its new math-space center. Hosts commit
  /// the move by rebuilding the series via `copyWith(x:..., y:...)`.
  /// Kept on the widget — not on the data model — so [ImageSeries] stays a
  /// pure, serializable definition. When `null`, drags have no effect.
  final void Function(ImageSeries series, Offset newCenter)?
  onImagePositionChanged;

  /// Linear or logarithmic axis scaling.
  final ScaleSpec? scale;

  /// Visual style. When `null`, the plot derives a default from
  /// the ambient [Theme.of] (or falls back to [PlotTheme.light]).
  final PlotTheme? theme;

  /// Backend that converts [spec] into sampled render data. Defaults to a
  /// [SyncExpressionSampler], which reads formulas with `MathParser`.
  final PlotSampler sampler;

  /// Parameter values injected into sampling. Plotter treats these as render
  /// inputs; consumers decide whether they come from sliders, animation, or
  /// external state.
  final PlotParameters parameters;

  /// Interactive draggable points mapping to variables.
  ///
  /// A drag publishes the new values on `PlotController.signals.parameters`;
  /// feed them back through [parameters] to move the curves. Without a
  /// controller there is nothing to read the drag from.
  final List<DraggablePoint> draggablePoints;

  /// What a tap and a drag on the canvas do while the user draws or moves
  /// something, in place of selecting a series and moving the view.
  final PlotTool? tool;

  /// Imperative controller attached when the plot mounts.
  final PlotController? controller;

  /// Starting pan/zoom offset before user interaction (when [controller] is
  /// null or to override the controller's initial state).
  final PanZoom? initialPanZoom;

  /// Custom control-dock buttons replacing the default zoom/fullscreen/help
  /// controls when non-null.
  final List<PlotDockItem>? dockItems;

  /// User-supplied overlays rendered above the plot canvas.
  final List<PlotOverlay> overlays;

  static final PlotSampler _defaultSampler = WidgetScopedSampler.instance;

  /// Standard widget constructor. Most parameters default to
  /// sensible values; pass [sampler] to sample another way.
  Plot({
    super.key,
    required this.spec,
    this.controller,
    this.initialPanZoom,
    this.viewport,
    this.interaction,
    this.grid = const CartesianGrid(),
    this.xAxis = const AxisStyle(),
    this.yAxis = const AxisStyle(),
    this.rightYAxis,
    this.annotations = const [],
    this.latexBuilder,
    this.legendLabelBuilder,
    this.textSeriesBuilder,
    this.onImagePositionChanged,
    this.scale,
    this.theme,
    PlotSampler? sampler,
    this.parameters = PlotParameters.empty,
    this.draggablePoints = const [],
    this.tool,
    this.dockItems,
    this.overlays = const [],
    this.chromeConfig = PlotChromeConfig.standard,
    this.renderers = const PlotRenderers.empty(),
  }) : sampler = sampler ?? _defaultSampler;

  @override
  State<Plot> createState() => _PlotState();

  /// This plot as the fullscreen route renders it: every parameter carried
  /// over, with the parent's resolved [sampler] and the pan/zoom captured on
  /// entry. New parameters must be added here too
  /// (pinned by `fullscreen_forwarding_test.dart`).
  Plot _fullscreenCopy({
    required Key key,
    required PlotSampler sampler,
    required PanZoom initialPanZoom,
  }) => Plot(
    key: key,
    spec: spec,
    controller: controller,
    initialPanZoom: initialPanZoom,
    viewport: viewport,
    interaction: interaction,
    grid: grid,
    xAxis: xAxis,
    yAxis: yAxis,
    rightYAxis: rightYAxis,
    annotations: annotations,
    latexBuilder: latexBuilder,
    legendLabelBuilder: legendLabelBuilder,
    textSeriesBuilder: textSeriesBuilder,
    onImagePositionChanged: onImagePositionChanged,
    scale: scale,
    theme: theme,
    sampler: sampler,
    parameters: parameters,
    draggablePoints: draggablePoints,
    tool: tool,
    dockItems: dockItems,
    overlays: overlays,
    chromeConfig: chromeConfig,
    renderers: renderers,
  );

  ResolvedConfig _buildConfig({
    PlotTheme? resolvedTheme,
    TextScaler textScaler = TextScaler.noScaling,
    bool boldText = false,
    PlotLocalizations localizations = const PlotLocalizations(),
  }) {
    return ResolvedConfig(
      viewport: settledViewport(viewport, spec.series),
      interaction: interaction ?? const PlotInteraction(),
      grid: grid,
      xAxis: xAxis,
      yAxis: yAxis,
      rightYAxis: rightYAxis,
      annotations: annotations,
      scale: scale ?? const ScaleSpec(),
      theme: resolvedTheme ?? theme ?? PlotTheme.light(),
      title: spec.title,
      chromeConfig: chromeConfig,
      renderers: renderers,
      textScaler: textScaler,
      boldText: boldText,
      localizations: localizations,
    );
  }
}
