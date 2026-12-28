part of 'grid_renderer.dart';

/// Where the lines of the visible grid cross.
///
/// Whatever snaps to the grid asks this, so a point lands on a crossing that
/// the user sees, on every type of grid and on logarithmic axes too.
final class GridPoints {
  /// The crossings of the grid that [ctx] shows, of its minor lines too with
  /// [withMinor].
  GridPoints(this.ctx, {this.withMinor = false});

  /// The view.
  final PlotRenderContext ctx;

  /// Whether visible minor lines count.
  final bool withMinor;

  late final PlotGrid _grid = GridRenderer.gridFor(ctx);

  late final List<double> _columns = _values(PlotAxis.x);
  late final List<double> _rows = _values(PlotAxis.left);

  /// The crossing next to [world], or `null` when there is no grid.
  Offset? nearest(Offset world) {
    if (!world.isFinite) return null;
    switch (_grid) {
      case NoGrid():
        return null;
      case final PolarGrid grid:
        return _nearestOnRings(grid, world);
      case final IsometricGrid grid:
        return _nearestOnTriangles(grid, world);
      case CartesianGrid() || DotGrid():
        final x = nearestX(world.dx);
        final y = nearestY(world.dy);
        return x == null || y == null ? null : Offset(x, y);
    }
  }

  /// The vertical grid line next to [x], for a point that only moves sideways.
  double? nearestX(double x) => _nearestOf(_columns, x, ctx.mapX);

  /// The horizontal grid line next to [y], for a point that only moves up and
  /// down.
  double? nearestY(double y) => _nearestOf(_rows, y, ctx.mapY);

  static double? _nearestOf(
    List<double> values,
    double value,
    double Function(double) position,
  ) {
    if (values.isEmpty || !value.isFinite) return null;
    final at = position(value);
    return values.reduce(
      (a, b) => (position(b) - at).abs() < (position(a) - at).abs() ? b : a,
    );
  }

  List<double> _values(PlotAxis axis) {
    final ticks = AxisTicks.of(ctx, axis);
    switch (_grid) {
      case NoGrid():
        return const [];
      case final DotGrid grid:
        return _spreadDots(
          ticks,
          axis == PlotAxis.x ? ctx.mapX : ctx.mapY,
          grid.dotRadius,
        );
      case final CartesianGrid grid when withMinor && grid.showMinor:
        final lines = _minorLines(ctx, axis, ticks, grid);
        return [
          ...ticks.major,
          ...lines.minor,
          if (grid.showSubMinor) ...lines.subMinor,
        ];
      default:
        return ticks.major;
    }
  }

  Offset? _nearestOnRings(PolarGrid grid, Offset world) {
    // Rings are round on the canvas, also when the axes have other units.
    final unit = polarPixelsPerUnit(ctx);
    var ring = polarRadialSpacing(ctx, unit);
    if (!isUsableSpacing(ring)) return null;
    var spoke = polarAngleStep(grid);
    if (withMinor) {
      ring /= _minorRings(grid, ring, unit);
      spoke /= _minorSpokes(grid);
    }
    final stretch = Offset(
      unit / (ctx.mapX(1) - ctx.mapX(0)).abs(),
      unit / (ctx.mapY(0) - ctx.mapY(1)).abs(),
    );
    final round = Offset(world.dx / stretch.dx, world.dy / stretch.dy);
    final radius = PlotMath.quantizeToStep(round.distance, ring);
    final angle = PlotMath.quantizeToStep(round.direction, spoke);
    double clean(double value) => value.abs() <= radius * 1e-12 ? 0 : value;
    return Offset(
      clean(radius * math.cos(angle)) * stretch.dx,
      clean(radius * math.sin(angle)) * stretch.dy,
    );
  }

  Offset? _nearestOnTriangles(IsometricGrid grid, Offset world) {
    final spacing = _isometricSpacing(ctx, grid);
    if (spacing == null) return null;
    final step = withMinor ? spacing.minor ?? spacing.major : spacing.major;
    // Lines of the first and the third direction; where they cross, a line of
    // the second one passes too. Line n has the distance n * step from zero.
    final a = _isometricAngle(grid);
    final b = a + 2 * math.pi / 3;
    double row(double angle) =>
        (world.dx * math.sin(angle) - world.dy * math.cos(angle)) / step;
    Offset crossing(double m, double n) =>
        Offset(
          n * math.cos(a) - m * math.cos(b),
          n * math.sin(a) - m * math.sin(b),
        ) *
        (step / math.sin(b - a));
    final (m, n) = (row(a).floorToDouble(), row(b).floorToDouble());
    final at = ctx.worldToCanvas(world);
    double distance(Offset p) => (ctx.worldToCanvas(p) - at).distanceSquared;
    return [
      for (final i in const [0, 1])
        for (final j in const [0, 1]) crossing(m + i, n + j),
    ].reduce((p, q) => distance(q) < distance(p) ? q : p);
  }
}
