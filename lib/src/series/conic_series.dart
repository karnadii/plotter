part of 'plot_series.dart';

/// A conic section: every point where
/// `a*x^2 + b*x*y + c*y^2 + d*x + e*y + f` is zero.
///
/// The six coefficients are expressions, so the conic can follow parameters,
/// from an ellipse through a parabola to a hyperbola:
/// `ConicSeries(a: '1', c: 'k', f: '-4')`. It is drawn from its exact shape, and
/// so stays smooth at any zoom, where an [ImplicitSeries] searches a grid.
///
/// For a conic given by its foci or by five points, use [ConicSeries.of].
final class ConicSeries extends ShapeSeries {
  /// The factor of `x^2`, as an expression.
  final String a;

  /// The factor of `x*y`, as an expression.
  final String b;

  /// The factor of `y^2`, as an expression.
  final String c;

  /// The factor of `x`, as an expression.
  final String d;

  /// The factor of `y`, as an expression.
  final String e;

  /// The constant term, as an expression.
  final String f;

  /// Creates a conic; coefficients that are left out are zero. Throws
  /// [ArgumentError] for a fixed coefficient that is not finite.
  ConicSeries({
    this.a = '0',
    this.b = '0',
    this.c = '0',
    this.d = '0',
    this.e = '0',
    this.f = '0',
    super.showLabel,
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
    for (final (name, value) in [
      ('a', a),
      ('b', b),
      ('c', c),
      ('d', d),
      ('e', e),
      ('f', f),
    ]) {
      _requireScalar(value, name);
    }
  }

  /// Draws [conic], such as `PlotConic.parabola(focus: ..., directrix: ...)`.
  factory ConicSeries.of(
    PlotConic conic, {
    bool showLabel = false,
    String? label,
    SeriesStyle? style,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide yAxis = YAxisSide.left,
    bool showInLegend = true,
    Object? id,
    bool visible = true,
  }) => ConicSeries(
    a: '${conic.a}',
    b: '${conic.b}',
    c: '${conic.c}',
    d: '${conic.d}',
    e: '${conic.e}',
    f: '${conic.f}',
    showLabel: showLabel,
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

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  ConicSeries copyWith({
    String? a,
    String? b,
    String? c,
    String? d,
    String? e,
    String? f,
    bool? showLabel,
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
  }) => ConicSeries(
    a: a ?? this.a,
    b: b ?? this.b,
    c: c ?? this.c,
    d: d ?? this.d,
    e: e ?? this.e,
    f: f ?? this.f,
    showLabel: showLabel ?? this.showLabel,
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

  @override
  ConicSeries transformedBy(PlotTransform transform, {Object? id}) {
    // A new point (x, y) is on it when the old point (px + qy + u, rx + sy + v)
    // was.
    final back = transform.inverse;
    final ui.Offset(dx: u, dy: v) = back.apply(ui.Offset.zero);
    final ui.Offset(dx: p, dy: r) =
        back.apply(const ui.Offset(1, 0)) - ui.Offset(u, v);
    final ui.Offset(dx: q, dy: s) =
        back.apply(const ui.Offset(0, 1)) - ui.Offset(u, v);
    String sum(List<double> factors) => PlotPoint.weightedSum([
      for (final (i, term) in [a, b, c, d, e, f].indexed) (factors[i], term),
    ]);
    return copyWith(
      a: sum([p * p, p * r, r * r, 0, 0, 0]),
      b: sum([2 * p * q, p * s + q * r, 2 * r * s, 0, 0, 0]),
      c: sum([q * q, q * s, s * s, 0, 0, 0]),
      d: sum([2 * p * u, p * v + r * u, 2 * r * v, p, r, 0]),
      e: sum([2 * q * u, q * v + s * u, 2 * s * v, q, s, 0]),
      f: sum([u * u, u * v, v * v, u, v, 1]),
      id: id,
    );
  }

  /// Equatable identity: the six coefficients plus the shared base fields.
  @override
  List<Object?> get props => [a, b, c, d, e, f, ...baseProps];
}
