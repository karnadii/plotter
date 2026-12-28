part of 'plot_series.dart';

/// A single dot in a [DotPlotSeries], placed at [value] and stacked at
/// integer [stack] level above the baseline.
final class DotPlotItem extends Equatable {
  /// Creates a dot at ([value], [stack]).
  const DotPlotItem({required this.value, required this.stack})
    : assert(stack >= 0, 'DotPlotItem: stack must be non-negative');

  /// The data-space x value of the dot.
  final double value;

  /// Zero-based stacking level; level 0 sits on the baseline.
  final int stack;

  /// Equatable identity: value and stack level.
  @override
  List<Object?> get props => [value, stack];
}

/// A strip of stacked dots (a dot plot), the discrete sibling of
/// [HistogramSeries]. Dots are supplied pre-binned so sampling stays a
/// pure passthrough; use [DotPlotSeries.fromValues] to bin raw values.
final class DotPlotSeries extends PlotSeries {
  /// The dots to render, in paint order.
  final List<DotPlotItem> dots;

  /// World-space distance between adjacent stack levels.
  final double stackSpacing;

  /// Dot radius in logical pixels; falls back to the series style when null.
  final double? radius;

  /// Creates a dot plot from precomputed dots.
  DotPlotSeries({
    required this.dots,
    this.stackSpacing = 0.08,
    this.radius,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) {
    if (!stackSpacing.isFinite || stackSpacing <= 0) {
      throw ArgumentError.value(
        stackSpacing,
        'stackSpacing',
        'must be finite and positive',
      );
    }
    for (final dot in dots) {
      if (!dot.value.isFinite) {
        throw ArgumentError.value(dot.value, 'dot.value', 'must be finite');
      }
    }
  }

  /// Bins [values] into [binCount] equal-width buckets and stacks dots that
  /// fall in the same bucket. Values outside [min]/[max] are clamped into the
  /// edge buckets.
  factory DotPlotSeries.fromValues(
    List<double> values, {
    required double min,
    required double max,
    int binCount = 20,
    double stackSpacing = 0.08,
    double? radius,
    String? label,
    SeriesStyle? style,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide yAxis = YAxisSide.left,
    bool showInLegend = true,
    Object? id,
    bool visible = true,
  }) {
    if (binCount < 1) {
      throw ArgumentError.value(binCount, 'binCount', 'must be positive');
    }
    if (!min.isFinite || !max.isFinite || max <= min) {
      throw ArgumentError.value(
        [min, max],
        'min/max',
        'must satisfy min < max',
      );
    }
    final width = (max - min) / binCount;
    final counts = List<int>.filled(binCount, 0);
    final centers = List<double>.filled(binCount, 0);
    for (final value in values) {
      if (!value.isFinite) continue;
      final clamped = value.clamp(min, max).toDouble();
      var index = ((clamped - min) / width).floor();
      if (index >= binCount) index = binCount - 1;
      if (index < 0) index = 0;
      counts[index]++;
      centers[index] = min + width * (index + 0.5);
    }
    final dots = <DotPlotItem>[];
    for (var i = 0; i < binCount; i++) {
      for (var stack = 0; stack < counts[i]; stack++) {
        dots.add(DotPlotItem(value: centers[i], stack: stack));
      }
    }
    return DotPlotSeries(
      dots: dots,
      stackSpacing: stackSpacing,
      radius: radius,
      label: label,
      style: style,
      color: color,
      lineWidth: lineWidth,
      dashPattern: dashPattern,
      yAxis: yAxis,
      showInLegend: showInLegend,
      id: id,
      visible: visible,
    );
  }

  /// Returns a copy with the given fields replaced.
  DotPlotSeries copyWith({
    List<DotPlotItem>? dots,
    double? stackSpacing,
    double? radius,
    bool clearRadius = false,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide? yAxis,
    bool? showInLegend,
    Object? id,
    bool clearId = false,
    bool? visible,
  }) => DotPlotSeries(
    dots: dots ?? this.dots,
    stackSpacing: stackSpacing ?? this.stackSpacing,
    radius: clearRadius ? null : (radius ?? this.radius),
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    lineWidth: lineWidth,
    dashPattern: dashPattern,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
    id: clearId ? null : (id ?? this.id),
    visible: visible ?? this.visible,
  );

  /// Equatable fields: all configuration that affects rendering or identity.
  @override
  List<Object?> get props => [dots, stackSpacing, radius, ...baseProps];
}
