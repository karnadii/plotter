part of 'plot_series.dart';

/// A single bar in a [BarChartSeries], pairing a categorical position with a signed length.
final class BarChartItem extends Equatable {
  /// The categorical position of this bar (x if vertical, y if horizontal).
  final double position;

  /// The bar length (signed: positive above baseline, negative below for
  /// profit/loss style charts).
  final double length;

  /// Creates a bar item with the given [position] and [length].
  const BarChartItem({required this.position, required this.length});

  /// Creates a bar-chart item after validating that both fields are finite.
  factory BarChartItem.checked({
    required double position,
    required double length,
  }) {
    _validateBarChartItem(position: position, length: length);
    return BarChartItem(position: position, length: length);
  }

  /// Equatable props: [position] and [length].
  @override
  List<Object?> get props => [position, length];
}

void _validateBarChartItem({required double position, required double length}) {
  requireFinite(position, 'position');
  requireFinite(length, 'length');
}

/// A categorical bar-chart series that renders a set of [BarChartItem]s along an axis.
final class BarChartSeries extends PlotSeries {
  /// The bars to render in order.
  final List<BarChartItem> bars;

  /// Whether bars extend vertically (true) or horizontally (false).
  final bool vertical;

  /// Bar width in absolute data-space units along the categorical axis,
  /// applied symmetrically as `position ± barWidth / 2` by the renderer
  /// (must be in `(0, 1]`; values near `1` suit unit-spaced categories).
  final double barWidth;

  /// Creates a bar-chart series; throws if [barWidth] falls outside
  /// `(0, 1]` or is non-finite, or if any bar is invalid.
  BarChartSeries({
    required this.bars,
    this.vertical = true,
    this.barWidth = 0.8,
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
    if (barWidth <= 0 || barWidth > 1 || !barWidth.isFinite) {
      throw ArgumentError.value(barWidth, 'barWidth', 'must be in (0, 1]');
    }
    for (final bar in bars) {
      _validateBarChartItem(position: bar.position, length: bar.length);
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates the width and every bar.
  BarChartSeries copyWith({
    List<BarChartItem>? bars,
    bool? vertical,
    double? barWidth,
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
  }) => BarChartSeries(
    bars: bars ?? this.bars,
    vertical: vertical ?? this.vertical,
    barWidth: barWidth ?? this.barWidth,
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

  /// Equatable props covering identity-relevant series state.
  @override
  List<Object?> get props => [bars, vertical, barWidth, ...baseProps];
}
