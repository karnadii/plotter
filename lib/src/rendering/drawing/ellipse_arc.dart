import 'dart:math' as math;
import 'dart:ui';

import '../../core/enums.dart';
import '../../core/plot_geometry.dart';
import 'geometry_helpers.dart';
import '../plot_render_context.dart';

/// An ellipse in data coordinates, or the part of one between two angles.
///
/// Circles, ellipses, arcs and angle marks are all drawn from this.
final class EllipseArc {
  /// The part of an ellipse that starts at [start] radians and goes on for
  /// [sweep] radians, counter-clockwise when that is positive.
  EllipseArc(
    this.center,
    double radiusX,
    double radiusY, {
    double rotation = 0,
    this.start = 0,
    this.sweep = 2 * math.pi,
  }) : _toStart = PlotGeometry.rotate(Offset(radiusX, 0), rotation),
       _toQuarter = PlotGeometry.rotate(Offset(0, radiusY), rotation);

  /// The middle of the ellipse.
  final Offset center;

  /// The angle where the arc starts.
  final double start;

  /// The angle that the arc covers.
  final double sweep;

  // From the center to the points at angle 0 and at a quarter turn.
  final Offset _toStart;
  final Offset _toQuarter;

  /// Whether the arc goes all the way round.
  bool get isFull => sweep.abs() >= 2 * math.pi - 1e-12;

  /// The point at [t], which goes from 0 to 1 along the arc.
  Offset at(double t) => _atAngle(start + sweep * t);

  Offset _atAngle(double angle) => _along(math.cos(angle), math.sin(angle));

  Offset _along(double cosine, double sine) =>
      center + _toStart * cosine + _toQuarter * sine;

  /// The outline on the canvas. With [toCenter] it is a sector: the arc and the
  /// two radii at its ends.
  Path path(PlotRenderContext ctx, YAxisSide yAxis, {bool toCenter = false}) {
    final path = Path();
    if (sweep.abs() < 1e-12) return path;
    final corner = toCenter && !isFull
        ? ctx.worldToCanvas(center, yAxis)
        : null;
    if (corner != null) path.moveTo(corner.dx, corner.dy);
    if (hasLogAxis(ctx)) {
      final run = mapWorldCurve(at, ctx: ctx, yAxis: yAxis, pieces: 48);
      if (corner == null) path.moveTo(run.canvas.first.dx, run.canvas.first.dy);
      for (final p in run.canvas) {
        path.lineTo(p.dx, p.dy);
      }
    } else {
      _addCubics(path, ctx, yAxis, fromCenter: corner != null);
    }
    if (corner != null || isFull) path.close();
    return path;
  }

  /// Points along the outline on the canvas, to put a label next to.
  List<Offset> points(PlotRenderContext ctx, YAxisSide yAxis) => [
    for (var i = 0; i <= 64; i++) ctx.worldToCanvas(at(i / 64), yAxis),
  ];

  /// Cubic Bezier curves of at most an eighth turn each, which miss a circle by
  /// less than a millionth of its radius. A linear axis only stretches them.
  ///
  /// One oval would do for a whole ellipse, but some desktop graphics drivers
  /// fill in the corners of a very large one.
  void _addCubics(
    Path path,
    PlotRenderContext ctx,
    YAxisSide yAxis, {
    required bool fromCenter,
  }) {
    final pieces = (sweep.abs() / (math.pi / 4) - 1e-9).ceil();
    final step = sweep / pieces;
    final handle = 4 / 3 * math.tan(step / 4);
    Offset canvas(double cosine, double sine) =>
        ctx.worldToCanvas(_along(cosine, sine), yAxis);
    final first = canvas(math.cos(start), math.sin(start));
    fromCenter
        ? path.lineTo(first.dx, first.dy)
        : path.moveTo(first.dx, first.dy);
    for (var i = 0; i < pieces; i++) {
      final from = start + step * i;
      final to = start + step * (i + 1);
      final (c0, s0) = (math.cos(from), math.sin(from));
      final (c1, s1) = (math.cos(to), math.sin(to));
      final p1 = canvas(c0 - handle * s0, s0 + handle * c0);
      final p2 = canvas(c1 + handle * s1, s1 - handle * c1);
      final p3 = canvas(c1, s1);
      path.cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);
    }
  }
}
