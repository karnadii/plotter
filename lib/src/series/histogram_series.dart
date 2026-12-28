part of 'plot_series.dart';

/// A single bin in a [HistogramSeries] defined by lower/upper edges and height.
final class HistogramItem extends Equatable {
  /// The lower edge of the bin.
  final double min;

  /// The upper edge of the bin (must satisfy [min] <= [max]).
  final double max;

  /// The bin count or density.
  final double height;

  /// Creates a histogram bin. This `const` form uses an `assert`
  /// for ordering — assertions are stripped in release builds, so
  /// prefer [HistogramItem.checked] when the inputs come from
  /// untrusted or dynamic sources; it validates with a runtime
  /// `ArgumentError` that survives `--release`.
  const HistogramItem({
    required this.min,
    required this.max,
    required this.height,
  }) : assert(min <= max, 'HistogramItem: min must be <= max');

  /// Creates a histogram bin after validating finiteness and ordering.
  factory HistogramItem.checked({
    required double min,
    required double max,
    required double height,
  }) {
    _validateHistogramItem(min: min, max: max, height: height);
    return HistogramItem(min: min, max: max, height: height);
  }

  /// Equatable identity: all three fields participate in `==` and `hashCode`.
  @override
  List<Object?> get props => [min, max, height];
}

void _validateHistogramItem({
  required double min,
  required double max,
  required double height,
}) {
  if (!min.isFinite) {
    throw ArgumentError.value(min, 'min', 'must be finite');
  }
  if (!max.isFinite) {
    throw ArgumentError.value(max, 'max', 'must be finite');
  }
  if (!height.isFinite) {
    throw ArgumentError.value(height, 'height', 'must be finite');
  }
  if (min > max) {
    throw ArgumentError.value([min, max], 'min/max', 'must satisfy min <= max');
  }
}

/// A [PlotSeries] rendering pre-binned histogram data as adjacent bars.
///
/// Contract (deliberately lenient): the renderer paints every finite
/// bin exactly as given — negative heights extend below the baseline,
/// overlapping or unsorted bins overdraw in paint order. Strictness
/// lives at the construction boundary (`HistogramSeries` throws on
/// non-finite edges/heights and inverted bins); the renderer itself
/// never throws on data, so a malformed bin degrades to a visible
/// bar instead of a blank frame.
final class HistogramSeries extends PlotSeries {
  /// The ordered bins to render; each entry supplies edges and height.
  final List<HistogramItem> bins;

  /// When `true`, bars grow vertically (heights along y); when `false`, horizontally.
  final bool vertical;

  /// Creates a histogram series; validates every bin's finiteness and ordering.
  HistogramSeries({
    required this.bins,
    this.vertical = true,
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
    for (final bin in bins) {
      _validateHistogramItem(min: bin.min, max: bin.max, height: bin.height);
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates every bin.
  HistogramSeries copyWith({
    List<HistogramItem>? bins,
    bool? vertical,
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
  }) => HistogramSeries(
    bins: bins ?? this.bins,
    vertical: vertical ?? this.vertical,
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

  /// Equatable identity: bins, orientation, and inherited [PlotSeries] fields.
  @override
  List<Object?> get props => [bins, vertical, ...baseProps];
}
