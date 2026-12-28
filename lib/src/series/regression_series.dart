part of 'plot_series.dart';

/// Model family for a [RegressionSeries].
enum RegressionModel {
  /// Straight line `y = a*x + b`.
  linear,

  /// Polynomial `y = c0 + c1*x + ... + cn*x^n` with [RegressionSeries.degree] = n.
  polynomial,

  /// Exponential `y = a*exp(b*x)` fitted in log space.
  exponential,
}

/// A least-squares regression curve fitted to explicit data points.
///
/// The sampler fits the model once per sampling pass and emits the fitted
/// polyline; [showResiduals] draws a segment from each sample to the fitted
/// curve. Coefficient export belongs to the host via the fitted geometry —
/// plotter stays a numeric drawing library.
final class RegressionSeries extends PlotSeries {
  /// Observed `(x, y)` samples used for the fit.
  final List<Offset> data;

  /// Model family to fit.
  final RegressionModel model;

  /// Polynomial degree (ignored for [RegressionModel.linear]).
  final int degree;

  /// Whether to draw residual segments from data to fitted curve.
  final bool showResiduals;

  /// Number of fitted points to sample across the x range.
  final int sampleCount;

  /// Creates a regression series.
  RegressionSeries({
    required this.data,
    this.model = RegressionModel.linear,
    this.degree = 2,
    this.showResiduals = false,
    this.sampleCount = 120,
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
    if (data.length < 2) {
      throw ArgumentError.value(data.length, 'data', 'needs at least 2 points');
    }
    if (degree < 1 || degree > 12) {
      throw ArgumentError.value(degree, 'degree', 'must be in [1, 12]');
    }
    if (sampleCount < 2 || sampleCount > 4000) {
      throw ArgumentError.value(
        sampleCount,
        'sampleCount',
        'must be in [2, 4000]',
      );
    }
    for (var i = 0; i < data.length; i++) {
      if (!data[i].dx.isFinite || !data[i].dy.isFinite) {
        throw ArgumentError.value(data[i], 'data[$i]', 'must be finite');
      }
    }
  }

  /// Returns a copy with the given fields replaced.
  RegressionSeries copyWith({
    List<Offset>? data,
    RegressionModel? model,
    int? degree,
    bool? showResiduals,
    int? sampleCount,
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
  }) => RegressionSeries(
    data: data ?? this.data,
    model: model ?? this.model,
    degree: degree ?? this.degree,
    showResiduals: showResiduals ?? this.showResiduals,
    sampleCount: sampleCount ?? this.sampleCount,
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

  /// Equatable fields: fit inputs and rendering options.
  @override
  List<Object?> get props => [
    data,
    model,
    degree,
    showResiduals,
    sampleCount,
    ...baseProps,
  ];
}
