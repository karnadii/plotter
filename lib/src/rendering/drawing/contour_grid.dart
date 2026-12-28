/// Lines and regions of a function that is known on a grid of points.
///
/// Implicit curves, inequalities and contour plots all come from here, so a
/// region always ends exactly where its boundary line runs.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;

import '../../core/axis_span.dart';
import '../../core/enums.dart';
import '../../frame/plot_frame.dart';
import 'path_utils.dart';
import '../plot_render_context.dart';

part 'contour_region_part.dart';
part 'contour_tracer_part.dart';

/// One connected piece of a contour, in canvas coordinates.
final class ContourLine {
  /// Creates a line through [points], which ends where it started when
  /// [closed].
  const ContourLine(this.points, {required this.closed});

  /// Points along the line. A closed line does not repeat its first point.
  final List<Offset> points;

  /// Whether the last point connects back to the first.
  final bool closed;

  /// Straight pieces of the line in drawing order.
  Iterable<LineSegment> get segments sync* {
    for (var i = 1; i < points.length; i++) {
      yield (start: points[i - 1], end: points[i]);
    }
    if (closed && points.length > 2) {
      yield (start: points.last, end: points.first);
    }
  }
}

/// Values of a function at the crossings of canvas columns and rows.
final class ContourGrid {
  /// Creates a grid of row-major [values], one per crossing of [columnX] and
  /// [rowY].
  ContourGrid({required this.values, required this.columnX, required this.rowY})
    : assert(values.length == columnX.length * rowY.length);

  /// Places a [grid] on the canvas of [ctx].
  factory ContourGrid.of(
    PlotRenderContext ctx,
    SampledGrid grid,
    YAxisSide yAxis,
  ) => ContourGrid(
    values: grid.values,
    columnX: _positions(grid.columns, grid.x, ctx.mapX),
    rowY: _positions(
      grid.rows,
      grid.y,
      (value) => ctx.mapYForAxis(value, yAxis),
    ),
  );

  static Float64List _positions(
    int count,
    AxisSpan span,
    double Function(double value) map,
  ) {
    final out = Float64List(count);
    for (var i = 0; i < count; i++) {
      out[i] = map(span.at(count == 1 ? 0 : i / (count - 1)));
    }
    return out;
  }

  /// Function values, row by row from the lowest Y.
  final List<double> values;

  /// Canvas X of every column.
  final Float64List columnX;

  /// Canvas Y of every row.
  final Float64List rowY;

  /// Number of columns.
  int get columns => columnX.length;

  /// Number of rows.
  int get rows => rowY.length;

  late final _Cells _cells = _Cells.of(values, columns);

  /// Traces where the function crosses [level].
  ///
  /// Neighbouring pieces are joined into long lines, so dashes run evenly and
  /// corners have proper joins. With [skipJumps] the function has to pass
  /// through [level]: a pole like that of `1/x` or a step like those of
  /// `floor(x)` changes sides without ever reaching it and leaves no line.
  List<ContourLine> linesAt(double level, {bool skipJumps = false}) {
    if (columns < 2 || rows < 2 || !level.isFinite) return const [];
    return [
      for (final traced in _cells.trace(level, skipJumps: skipJumps))
        ..._place(traced),
    ];
  }

  /// Puts a traced line on the canvas. It breaks where the canvas has no place
  /// for a point.
  Iterable<ContourLine> _place(_TracedLine traced) sync* {
    final count = values.length;
    var points = <Offset>[];
    var whole = true;
    for (final (i, edge) in traced.edges.indexed) {
      final t = traced.fractions[i];
      final Offset at;
      if (edge >= count) {
        final row = (edge - count) ~/ columns;
        at = Offset(
          columnX[(edge - count) % columns],
          rowY[row] + (rowY[row + 1] - rowY[row]) * t,
        );
      } else {
        final column = edge % columns;
        at = Offset(
          columnX[column] + (columnX[column + 1] - columnX[column]) * t,
          rowY[edge ~/ columns],
        );
      }
      if (at.isFinite) {
        points.add(at);
        continue;
      }
      whole = false;
      if (points.length > 1) yield ContourLine(points, closed: false);
      points = [];
    }
    if (points.length > 1) {
      yield ContourLine(points, closed: whole && traced.closed);
    }
  }

  /// Area where the function lies in `[lower, upper)`.
  Path regionPath({
    double lower = double.negativeInfinity,
    double upper = double.infinity,
  }) => regionPaths([lower, upper]).single;

  /// The areas between each of the ascending [bounds] and the next one.
  ///
  /// All cells of an area go into one path. Filled once, it has neither seams
  /// nor double coverage between cells, also with a translucent paint.
  List<Path> regionPaths(List<double> bounds) {
    if (columns < 2 || rows < 2) {
      return [for (var i = 1; i < bounds.length; i++) Path()];
    }
    final stepX = (columnX.last - columnX.first) / (columns - 1);
    final stepY = (rowY.last - rowY.first) / (rows - 1);
    if (!_isEven(columnX, stepX) || !_isEven(rowY, stepY)) {
      return _RegionBuilder(_cells, bounds, columnX, rowY).build();
    }
    // The areas only have to be stretched and moved, not made again.
    final onCanvas = Float64List(16)
      ..[0] = stepX
      ..[5] = stepY
      ..[10] = 1
      ..[12] = columnX.first
      ..[13] = rowY.first
      ..[15] = 1;
    return [
      for (final path in _cells.regions(bounds)) path.transform(onCanvas),
    ];
  }

  /// Whether [positions] are [step] apart, to a hundredth of a pixel.
  ///
  /// A grid of a sampler always is, on a log axis too. One from an app may not
  /// be.
  static bool _isEven(Float64List positions, double step) {
    for (var i = 1; i < positions.length; i++) {
      final expected = positions.first + step * i;
      if (!((positions[i] - expected).abs() <= 0.01)) return false;
    }
    return true;
  }
}

double _edgeFraction(double a, double b, double level) =>
    a == b ? 0 : ((level - a) / (b - a)).clamp(0.0, 1.0).toDouble();

/// Strokes [lines] with [paint], dashed by [dashPattern] when it is not empty.
///
/// The dashes keep their rhythm along each line and start anew on the next.
void strokeContourLines(
  Canvas canvas,
  List<ContourLine> lines,
  Paint paint,
  List<double>? dashPattern,
) {
  if (dashPattern == null || dashPattern.isEmpty) {
    final path = Path();
    for (final line in lines) {
      if (line.points.length > 1) path.addPolygon(line.points, line.closed);
    }
    canvas.drawPath(path, paint);
    return;
  }
  drawDashes(canvas, dashedContourPath(lines, dashPattern), paint);
}

/// The dashes of [lines] as one path.
Path dashedContourPath(List<ContourLine> lines, List<double> dashPattern) {
  final path = Path();
  for (final line in lines) {
    path.addPath(
      dashedLineSegmentsPath(line.segments, dashPattern),
      Offset.zero,
    );
  }
  return path;
}

/// Nearest point to [target] on any of [lines], or `null` without lines.
({Offset point, double distance})? nearestOnContour(
  List<ContourLine> lines,
  Offset target,
) {
  ({Offset point, double distance})? best;
  for (final line in lines) {
    for (final (:start, :end) in line.segments) {
      final along = end - start;
      final length = along.distanceSquared;
      final t = length == 0
          ? 0.0
          : (((target - start).dx * along.dx + (target - start).dy * along.dy) /
                    length)
                .clamp(0.0, 1.0);
      final point = start + along * t;
      final distance = (target - point).distance;
      if (best == null || distance < best.distance) {
        best = (point: point, distance: distance);
      }
    }
  }
  return best;
}

/// Middle of the longest stretch of [lines] inside [area].
///
/// The best place for a label: far from the ends and from short loops.
Offset? contourLabelAnchor(List<ContourLine> lines, Rect area) {
  Offset? anchor;
  var longest = 0.0;
  for (final line in lines) {
    final run = <LineSegment>[];
    var length = 0.0;
    void close() {
      if (length > longest) {
        longest = length;
        var rest = length / 2;
        for (final (:start, :end) in run) {
          final step = (end - start).distance;
          if (step >= rest) {
            anchor = Offset.lerp(start, end, step == 0 ? 0 : rest / step);
            break;
          }
          rest -= step;
        }
      }
      run.clear();
      length = 0;
    }

    for (final segment in line.segments) {
      if (area.contains(segment.start) && area.contains(segment.end)) {
        run.add(segment);
        length += (segment.end - segment.start).distance;
      } else {
        close();
      }
    }
    close();
  }
  return anchor;
}
