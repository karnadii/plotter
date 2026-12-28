part of 'plot_series.dart';

/// The five-number summary (plus optional outliers) for a single box in a [BoxPlotSeries].
final class BoxPlotItem extends Equatable {
  /// The categorical position of this box.
  final double position; // x if vertical, y if horizontal

  /// The lower whisker value.
  final double min;

  /// The first quartile.
  final double q1;

  /// The median value.
  final double median;

  /// The third quartile.
  final double q3;

  /// The upper whisker value.
  final double max;

  /// Outlier values drawn outside the whiskers.
  final List<double> outliers;

  /// Creates a box-plot summary item.
  const BoxPlotItem({
    required this.position,
    required this.min,
    required this.q1,
    required this.median,
    required this.q3,
    required this.max,
    this.outliers = const [],
  }) : assert(min <= q1, 'BoxPlotItem: min must be <= q1.'),
       assert(q1 <= median, 'BoxPlotItem: q1 must be <= median.'),
       assert(median <= q3, 'BoxPlotItem: median must be <= q3.'),
       assert(q3 <= max, 'BoxPlotItem: q3 must be <= max.');

  /// Creates a box-plot summary item after validating quartile ordering.
  factory BoxPlotItem.checked({
    required double position,
    required double min,
    required double q1,
    required double median,
    required double q3,
    required double max,
    List<double> outliers = const [],
  }) {
    _validateBoxPlotItem(
      position: position,
      min: min,
      q1: q1,
      median: median,
      q3: q3,
      max: max,
      outliers: outliers,
    );
    return BoxPlotItem(
      position: position,
      min: min,
      q1: q1,
      median: median,
      q3: q3,
      max: max,
      outliers: outliers,
    );
  }

  /// Fields used for [==] and [hashCode].
  @override
  List<Object?> get props => [position, min, q1, median, q3, max, outliers];
}

void _validateBoxPlotItem({
  required double position,
  required double min,
  required double q1,
  required double median,
  required double q3,
  required double max,
  required List<double> outliers,
}) {
  for (final entry in <String, double>{
    'position': position,
    'min': min,
    'q1': q1,
    'median': median,
    'q3': q3,
    'max': max,
  }.entries) {
    requireFinite(entry.value, entry.key);
  }
  for (var i = 0; i < outliers.length; i++) {
    if (!outliers[i].isFinite) {
      throw ArgumentError.value(
        outliers[i],
        'outliers',
        'must contain only finite values',
      );
    }
  }
  if (min > q1 || q1 > median || median > q3 || q3 > max) {
    throw ArgumentError.value(
      [min, q1, median, q3, max],
      'min/q1/median/q3/max',
      'must be sorted in nondecreasing order',
    );
  }
}

/// A series of box-and-whisker plots.
final class BoxPlotSeries extends PlotSeries {
  /// The box entries to render, in plot order.
  final List<BoxPlotItem> boxes;

  /// When true, boxes run vertically along the categorical axis.
  final bool vertical;

  /// Box thickness in data units along the categorical axis. Values
  /// around `0.5` suit unit-spaced categories; the renderer adds
  /// `±boxWidth/2` in data space, so non-unit-spaced positions scale
  /// proportionally.
  final double boxWidth;

  /// Creates a box-plot series from precomputed [BoxPlotItem] summaries.
  BoxPlotSeries({
    required this.boxes,
    this.vertical = true,
    this.boxWidth = 0.5,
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
    if (boxWidth <= 0 || !boxWidth.isFinite) {
      throw ArgumentError.value(boxWidth, 'boxWidth', 'must be positive');
    }
    for (final box in boxes) {
      _validateBoxPlotItem(
        position: box.position,
        min: box.min,
        q1: box.q1,
        median: box.median,
        q3: box.q3,
        max: box.max,
        outliers: box.outliers,
      );
    }
  }

  /// Skips per-box revalidation. Only [fromData] (whose boxes come
  /// from [_boxPlotItemFromData] → [BoxPlotItem.checked]) may use this:
  /// every other construction path goes through the validating
  /// constructor above so fail-loud release semantics are preserved.
  BoxPlotSeries._prevalidated({
    required this.boxes,
    this.vertical = true,
    this.boxWidth = 0.5,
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
    if (boxWidth <= 0 || !boxWidth.isFinite) {
      throw ArgumentError.value(boxWidth, 'boxWidth', 'must be positive');
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates boxes and width.
  BoxPlotSeries copyWith({
    List<BoxPlotItem>? boxes,
    bool? vertical,
    double? boxWidth,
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
  }) => BoxPlotSeries(
    boxes: boxes ?? this.boxes,
    vertical: vertical ?? this.vertical,
    boxWidth: boxWidth ?? this.boxWidth,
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

  /// Fields used for [==] and [hashCode].
  @override
  List<Object?> get props => [boxes, vertical, boxWidth, ...baseProps];

  /// Creates a [BoxPlotSeries] from raw sample values, computing the
  /// five-number summary (min, Q1, median, Q3, max) per entry.
  ///
  /// Quartiles use the **Moore-McCabe** method: for an odd-length
  /// sample the overall median is excluded from the halves whose
  /// medians become Q1 and Q3, matching standard introductory statistics
  /// conventions.
  ///
  /// Outliers follow Tukey's 1.5·IQR fences. When
  /// [includeOutliers] is true (the default), values outside the
  /// fences are reported in [BoxPlotItem.outliers] and the whisker
  /// endpoints are the most extreme in-fence values; when false,
  /// the whiskers span the full sample range and `outliers` is
  /// empty.
  ///
  /// Each entry needs at least 2 samples (a single sample has no
  /// defined quartiles and throws [ArgumentError]).
  factory BoxPlotSeries.fromData({
    required List<({double position, List<double> values})> entries,
    bool includeOutliers = true,
    bool vertical = true,
    double boxWidth = 0.5,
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
    final boxes = [
      for (final entry in entries)
        _boxPlotItemFromData(
          position: entry.position,
          values: entry.values,
          includeOutliers: includeOutliers,
        ),
    ];
    // Boxes are already checked at construction — skip revalidation.
    return BoxPlotSeries._prevalidated(
      boxes: boxes,
      vertical: vertical,
      boxWidth: boxWidth,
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
}

BoxPlotItem _boxPlotItemFromData({
  required double position,
  required List<double> values,
  required bool includeOutliers,
}) {
  if (values.length < 2) {
    throw ArgumentError.value(
      values,
      'values',
      'need at least 2 samples to compute quartiles',
    );
  }
  for (final v in values) {
    requireFinite(v, 'values');
  }

  final sorted = [...values]..sort();
  final median = _medianOfSorted(sorted);
  final halfLen = sorted.length ~/ 2;
  final lower = sorted.sublist(0, sorted.length.isOdd ? halfLen : halfLen);
  final upper = sorted.sublist(sorted.length.isOdd ? halfLen + 1 : halfLen);
  final q1 = _medianOfSorted(lower);
  final q3 = _medianOfSorted(upper);

  if (!includeOutliers) {
    // Validated construction: position finiteness and quartile ordering
    // are enforced at runtime (not just asserts) so release builds
    // cannot smuggle a NaN position into the renderer.
    return BoxPlotItem.checked(
      position: position,
      min: sorted.first,
      q1: q1,
      median: median,
      q3: q3,
      max: sorted.last,
    );
  }

  final iqr = q3 - q1;
  final lowerFence = q1 - 1.5 * iqr;
  final upperFence = q3 + 1.5 * iqr;
  final outliers = <double>[];
  double? whiskerMin;
  double? whiskerMax;
  for (final v in sorted) {
    if (v < lowerFence || v > upperFence) {
      outliers.add(v);
    } else {
      whiskerMin ??= v;
      whiskerMax = v;
    }
  }

  return BoxPlotItem.checked(
    position: position,
    min: whiskerMin ?? sorted.first,
    q1: q1,
    median: median,
    q3: q3,
    max: whiskerMax ?? sorted.last,
    outliers: outliers,
  );
}

double _medianOfSorted(List<double> sorted) {
  final n = sorted.length;
  if (n == 0) {
    throw ArgumentError('Cannot compute median of an empty list');
  }
  if (n.isOdd) return sorted[n ~/ 2];
  return (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
}
