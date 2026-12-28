import 'package:material_ui/material_ui.dart';

import '../config/plot_interaction.dart';
import '../config/viewport_spec.dart' as vp;
import '../series/plot_parameters.dart';
import '../series/plot_spec.dart';
import '../series/plot_series.dart';
import '../style/plot_theme.dart';
import 'plot.dart';
import 'reduced_motion.dart';

/// Draws a [ParametricSeries] from its start to its end, over and over.
///
/// The whole path lies below as a faint line, and the curve runs along it. With
/// [reverse] it then goes back the same way. Someone who asked their device for
/// less motion sees the whole curve at rest.
///
/// ```dart
/// SeriesTraceAnimation(
///   series: ParametricSeries(
///     xExpression: 'cos(3 * t)',
///     yExpression: 'sin(2 * t)',
///   ),
///   tStart: 0,
///   tEnd: 6 * pi,
///   duration: Duration(seconds: 4),
/// )
/// ```
class SeriesTraceAnimation extends StatefulWidget {
  /// The series to trace. Only the `xExpression`, `yExpression`,
  /// `tMin`, and styling fields are read; `tMax` is overwritten.
  /// Must be a [ParametricSeries] — `PolarSeries` is not
  /// supported (it has a closed loop where "tracing" is less
  /// natural). For polar, follow the manual split-pair recipe
  /// in `doc/series.md`.
  final ParametricSeries series;

  /// The `t` value at animation phase 0. The active curve's `tMax`
  /// starts at this value.
  final double tStart;

  /// The `t` value at animation phase 1. The active curve's `tMax`
  /// ends at this value, and the shadow's `tMax` is fixed here.
  final double tEnd;

  /// How long one forward (or, with [reverse], forward or backward) pass
  /// takes. Total runtime is `duration` per forward pass or
  /// `2 * duration` per ping-pong cycle.
  final Duration duration;

  /// When `true` (the default) the animation reverses on each
  /// cycle, so the active curve retraces back to `tStart` before
  /// the cycle restarts. When `false` the animation snaps back
  /// to `tStart` at the end of each forward pass.
  final bool reverse;

  /// Whether the curve moves. When `false` it stays where it is.
  ///
  /// Give people a button for this next to a curve that moves for longer than
  /// a few seconds, as some cannot read a page on which something moves.
  final bool playing;

  /// Stroke color for the shadow (full-path) curve. Defaults
  /// to `series.color.withValues(alpha: 0.15)` when [series] has
  /// an explicit color, otherwise `Colors.grey.withValues(alpha:
  /// 0.15)`.
  final Color? shadowColor;

  /// Stroke color for the active (animated) curve. Defaults
  /// to `series.color`, or `Colors.blue` when the input series
  /// has no explicit color.
  final Color? activeColor;

  /// Forwarded to the child [Plot].
  final PlotTheme? theme;

  /// Forwarded to the child [Plot].
  final PlotInteraction? interaction;

  /// Forwarded to the child [Plot].
  final vp.ViewportSpec? viewport;

  /// Forwarded to the child [Plot] unchanged. The widget does
  /// not manage parameter values itself — it only animates the
  /// active curve's `tMax`.
  final PlotParameters parameters;

  /// `const` constructor. Asserts: `tEnd > tStart`.
  const SeriesTraceAnimation({
    super.key,
    required this.series,
    required this.tStart,
    required this.tEnd,
    this.duration = const Duration(seconds: 4),
    this.reverse = true,
    this.playing = true,
    this.shadowColor,
    this.activeColor,
    this.theme,
    this.interaction,
    this.viewport,
    this.parameters = PlotParameters.empty,
  }) : assert(tEnd > tStart, 'tEnd must be greater than tStart');

  @override
  State<SeriesTraceAnimation> createState() => _SeriesTraceAnimationState();
}

class _SeriesTraceAnimationState extends State<SeriesTraceAnimation>
    with SingleTickerProviderStateMixin {
  /// The parameter that the moving end follows.
  ///
  /// The formula stays the same this way, so the plot reads it once and keeps
  /// its view, its history and the selected series.
  static const String _end = '_trace_end';

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late PlotSpec _spec = _buildSpec();
  bool? _isReduced;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.maybeDisableAnimationsOf(context);
    final isReduced = prefersReducedMotion(context);
    if (isReduced == _isReduced) return;
    _isReduced = isReduced;
    _run();
  }

  @override
  void didUpdateWidget(covariant SeriesTraceAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    _spec = _buildSpec();
    if (widget.duration != oldWidget.duration ||
        widget.reverse != oldWidget.reverse ||
        widget.playing != oldWidget.playing) {
      _controller.duration = widget.duration;
      _run();
    }
  }

  /// Goes on from where the curve is, or stops there.
  void _run() {
    if (_isReduced ?? false) {
      _controller.value = 1;
    } else if (widget.playing) {
      _controller.repeat(reverse: widget.reverse);
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  PlotSpec _buildSpec() {
    final color = widget.series.style?.color;
    return PlotSpec(
      series: [
        _part(
          tMax: '${widget.tEnd}',
          color:
              widget.shadowColor ??
              (color ?? Colors.grey).withValues(alpha: 0.15),
          showInLegend: false,
        ),
        _part(
          tMax: _end,
          color: widget.activeColor ?? color ?? Colors.blue,
          label: widget.series.label,
          showInLegend: widget.series.showInLegend,
        ),
      ],
    );
  }

  ParametricSeries _part({
    required String tMax,
    required Color color,
    required bool showInLegend,
    String? label,
  }) => ParametricSeries.family(
    xExpressions: widget.series.xExpressions,
    yExpressions: widget.series.yExpressions,
    tMin: widget.series.tMin,
    tMax: tMax,
    variable: widget.series.variable,
    label: label,
    color: color,
    lineWidth: widget.series.style?.lineWidth,
    dashPattern: widget.series.style?.dashPattern,
    style: widget.series.style,
    yAxis: widget.series.yAxis,
    showInLegend: showInLegend,
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Plot(
      spec: _spec,
      theme: widget.theme,
      interaction: widget.interaction,
      viewport: widget.viewport,
      parameters: widget.parameters.withValue(
        _end,
        widget.tStart + (widget.tEnd - widget.tStart) * _controller.value,
      ),
    ),
  );
}
