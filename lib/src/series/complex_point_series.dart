part of 'plot_series.dart';

/// Plots complex values on the plane `(re, im)`, reusing point styling.
///
/// Values come from expression pairs evaluated against plot parameters:
/// [realExpressions] and [imaginaryExpressions] must have equal length and
/// the i-th pair forms one point. This keeps complex arithmetic in the host
/// grammar while plotter owns only the mapping and rendering.
final class ComplexPointSeries extends PlotSeries {
  /// Expressions for the real parts.
  final List<String> realExpressions;

  /// Expressions for the imaginary parts.
  final List<String> imaginaryExpressions;

  /// Creates a single complex value at (`realExpression`, `imaginaryExpression`).
  ComplexPointSeries({
    required String realExpression,
    required String imaginaryExpression,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) : realExpressions = [realExpression],
       imaginaryExpressions = [imaginaryExpression];

  /// Creates a complex point family series from matching expression lists.
  ///
  /// Both expression lists are defensively copied so post-construction
  /// mutation by the caller cannot desync the pairs or trigger a
  /// `RangeError` in the sampler.
  ComplexPointSeries.family({
    required List<String> realExpressions,
    required List<String> imaginaryExpressions,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) : realExpressions = List<String>.of(realExpressions),
       imaginaryExpressions = List<String>.of(imaginaryExpressions) {
    if (realExpressions.isEmpty ||
        realExpressions.length != imaginaryExpressions.length) {
      throw ArgumentError(
        'ComplexPointSeries.family: real/imaginary expression lists must be '
        'non-empty and of equal length',
      );
    }
  }

  /// Returns a copy with the given fields replaced.
  ComplexPointSeries copyWith({
    List<String>? realExpressions,
    List<String>? imaginaryExpressions,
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
  }) => ComplexPointSeries.family(
    realExpressions: realExpressions ?? this.realExpressions,
    imaginaryExpressions: imaginaryExpressions ?? this.imaginaryExpressions,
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

  /// Equatable fields: complex expressions and base fields.
  @override
  List<Object?> get props => [
    realExpressions,
    imaginaryExpressions,
    ...baseProps,
  ];

  /// Default legend label for the i-th value.
  @override
  String defaultLabel(int index) => 'z${index + 1}';
}
