import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/drawing/contour_grid.dart';

/// Samples [f] on a square of [n] by [n] points from -4 to 4, drawn 100 pixels
/// per unit with the origin in the middle.
ContourGrid _grid(double Function(double x, double y) f, {int n = 81}) {
  double at(int i) => -4 + 8 * i / (n - 1);
  return ContourGrid(
    values: [
      for (var row = 0; row < n; row++)
        for (var column = 0; column < n; column++) f(at(column), at(row)),
    ],
    columnX: Float64List.fromList([
      for (var i = 0; i < n; i++) (at(i) + 4) * 100,
    ]),
    rowY: Float64List.fromList([for (var i = 0; i < n; i++) (4 - at(i)) * 100]),
  );
}

/// One cell of 100 by 100 pixels with the given corner values.
ContourGrid _cell(
  double bottomLeft,
  double bottomRight,
  double topLeft,
  double topRight,
) => ContourGrid(
  values: [bottomLeft, bottomRight, topLeft, topRight],
  columnX: Float64List.fromList([0, 100]),
  rowY: Float64List.fromList([100, 0]),
);

double _length(ContourLine line) =>
    line.segments.fold(0.0, (sum, s) => sum + (s.end - s.start).distance);

void main() {
  group('lines', () {
    test('a circle is one closed line', () {
      final lines = _grid((x, y) => x * x + y * y - 4).linesAt(0);
      expect(lines, hasLength(1));
      expect(lines.single.closed, isTrue);
      expect(_length(lines.single), closeTo(2 * math.pi * 200, 5));
      for (final p in lines.single.points) {
        expect((p - const Offset(400, 400)).distance, closeTo(200, 1));
      }
    });

    test('a line across the grid is one open line', () {
      final lines = _grid((x, y) => y - 0.31 * x - 0.02).linesAt(0);
      expect(lines, hasLength(1));
      expect(lines.single.closed, isFalse);
      expect(
        _length(lines.single),
        closeTo(800 * math.sqrt(1 + 0.31 * 0.31), 1),
      );
    });

    test('two pieces stay apart', () {
      final lines = _grid((x, y) => x * x - y * y - 1).linesAt(0);
      expect(lines, hasLength(2));
      expect(lines.every((l) => !l.closed), isTrue);
    });

    test('a pole or a step leaves no line when jumps are skipped', () {
      double pole(double x, double y) => 1 / (x - 0.03);
      expect(_grid(pole).linesAt(0), isNotEmpty);
      expect(_grid(pole).linesAt(0, skipJumps: true), isEmpty);
      double step(double x, double y) => x.floorToDouble() - 0.5;
      expect(_grid(step).linesAt(0, skipJumps: true), isEmpty);
      // The graph of 1/x itself is kept, only its pole is not.
      final graph = _grid((x, y) => y - 1 / (x - 0.03))
          .linesAt(0, skipJumps: true);
      expect(graph, hasLength(2));
      for (final line in graph) {
        for (final p in line.points) {
          final x = p.dx / 100 - 4 - 0.03;
          final y = 4 - p.dy / 100;
          expect((x * y - 1).abs(), lessThan(0.3), reason: '$x, $y');
        }
      }
    });

    test('the crossing does not depend on the size of the values', () {
      for (final scale in [1.0, 1e-300, 1e308]) {
        final line = _cell(-scale, scale, -scale, scale).linesAt(0).single;
        expect(line.points.map((p) => p.dx), everyElement(closeTo(50, 1e-9)));
      }
    });

    test('the middle of a saddle decides which corners belong together', () {
      // Top left and bottom right are above, and so is the middle.
      final joined = _cell(-1, 2, 2, -1).linesAt(0);
      // The same corners with a low middle.
      final apart = _cell(-1, 0.6, 0.6, -1).linesAt(0);
      Set<bool> nearTopLeft(List<ContourLine> lines) => {
        for (final line in lines) line.points.every((p) => p.dx + p.dy < 100.1),
      };
      expect(joined, hasLength(2));
      expect(apart, hasLength(2));
      expect(
        joined.every(
          (l) =>
              l.points.every((p) => p.dx < 100 && p.dy > 0) ||
              l.points.every((p) => p.dx > 0 && p.dy < 100),
        ),
        isTrue,
      );
      expect(nearTopLeft(apart), {true, false});
    });

    test('the lines move with the canvas', () {
      const count = 5;
      final values = [
        for (var row = 0; row < count; row++)
          for (var column = 0; column < count; column++) column - 1.5,
      ];
      ContourGrid at(double left, double step) => ContourGrid(
        values: values,
        columnX: Float64List.fromList([
          for (var i = 0; i < count; i++) left + i * step,
        ]),
        rowY: Float64List.fromList([
          for (var i = 0; i < count; i++) 90 - i * 9,
        ]),
      );
      Set<double> crossings(ContourGrid grid) => {
        for (final point in grid.linesAt(0).single.points) point.dx,
      };
      expect(crossings(at(0, 10)), {15});
      expect(crossings(at(100, 20)), {130});
    });

    test('undefined values leave a gap', () {
      final lines = _grid((x, y) => x > 0 ? double.nan : x * x + y * y - 4)
          .linesAt(0);
      expect(lines, hasLength(1));
      expect(lines.single.closed, isFalse);
      expect(_length(lines.single), closeTo(math.pi * 200, 20));
      expect(_grid((x, y) => double.nan).linesAt(0), isEmpty);
      expect(_grid((x, y) => 1).linesAt(double.nan), isEmpty);
    });

    test('dashes keep their rhythm all the way around', () {
      final lines = _grid((x, y) => x * x + y * y - 4).linesAt(0);
      final path = dashedContourPath(lines, const [10, 6]);
      final dashes = <double>[];
      Offset? previousEnd;
      for (final metric in path.computeMetrics()) {
        final start = metric.getTangentForOffset(0)!.position;
        final continues =
            previousEnd != null && (start - previousEnd).distance < 0.01;
        if (continues) {
          dashes.last += metric.length;
        } else {
          dashes.add(metric.length);
        }
        previousEnd = metric.getTangentForOffset(metric.length)!.position;
      }
      expect(dashes.length, closeTo(_length(lines.single) / 16, 1.5));
      expect(dashes.take(dashes.length - 1), everyElement(closeTo(10, 0.1)));
    });
  });

  group('regions', () {
    Future<List<int>> alphaOf(Path path) async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawPath(path, Paint()..color = const Color(0x80000000));
      final image = await recorder.endRecording().toImage(800, 800);
      final bytes = (await image.toByteData())!.buffer.asUint8List();
      image.dispose();
      return [for (var i = 3; i < bytes.length; i += 4) bytes[i]];
    }

    test('a translucent region has one even shade', () async {
      final alpha = await alphaOf(
        _grid((x, y) => x * x + y * y - 4).regionPath(upper: 0),
      );
      var area = 0;
      for (var y = 0; y < 800; y++) {
        for (var x = 0; x < 800; x++) {
          final r = math.sqrt(
            math.pow(x + 0.5 - 400, 2) + math.pow(y + 0.5 - 400, 2),
          );
          final a = alpha[y * 800 + x];
          if (r < 197) expect(a, closeTo(128, 1), reason: '$x, $y');
          if (r > 203) expect(a, 0, reason: '$x, $y');
          if (a > 64) area++;
        }
      }
      expect(area, closeTo(math.pi * 200 * 200, 400));
    });

    test('the two sides of a level cover everything once', () async {
      final grid = _grid((x, y) => math.sin(2 * x) * math.cos(2 * y) + 0.1);
      final below = await alphaOf(grid.regionPath(upper: 0));
      final above = await alphaOf(grid.regionPath(lower: 0));
      for (var i = 0; i < below.length; i += 7) {
        expect(below[i] + above[i], closeTo(128, 6));
      }
    });

    test('a missing value leaves a hole', () async {
      final grid = _grid((x, y) => x * x + y * y < 1 ? double.nan : 1);
      for (final region in [
        grid.regionPath(lower: 0),
        grid.regionPath(upper: 2),
        grid.regionPath(lower: 0, upper: 2),
      ]) {
        final alpha = await alphaOf(region);
        expect(alpha[400 * 800 + 400], 0);
        expect(alpha[400 * 800 + 700], closeTo(128, 1));
      }
    });

    test('an infinite value still has a side', () async {
      final alpha = await alphaOf(_grid((x, y) => 1 / x).regionPath(lower: 0));
      for (var x = 410; x < 800; x += 5) {
        expect(alpha[400 * 800 + x], closeTo(128, 1), reason: 'x = $x');
      }
      expect(alpha[400 * 800 + 380], 0);
    });
  });

  group('areas between many levels', () {
    /// Goes through [rounds] grids of random size and with [values], and looks
    /// at random places of every cell.
    void check({
      required double Function(math.Random random) values,
      required bool isEven,
      int rounds = 60,
    }) {
      const bounds = [
        double.negativeInfinity,
        -1.0,
        0.0,
        0.5,
        1.0,
        double.infinity,
      ];
      final random = math.Random(7);
      Float64List positions(int count) {
        var at = 0.0;
        return Float64List.fromList([
          for (var i = 0; i < count; i++)
            at += isEven ? 20 : 5 + random.nextDouble() * 40,
        ]);
      }

      for (var round = 0; round < rounds; round++) {
        final columnX = positions(2 + random.nextInt(9));
        final rowY = positions(2 + random.nextInt(9));
        final columns = columnX.length;
        final grid = ContourGrid(
          values: [
            for (var i = 0; i < columns * rowY.length; i++) values(random),
          ],
          columnX: columnX,
          rowY: rowY,
        );
        final areas = grid.regionPaths(bounds);
        for (var row = 0; row < rowY.length - 1; row++) {
          for (var column = 0; column < columns - 1; column++) {
            final low = row * columns + column;
            final corners = [
              for (final i in [low, low + 1, low + columns, low + columns + 1])
                grid.values[i],
            ];
            for (var i = 0; i < 5; i++) {
              final at = Offset(
                ui.lerpDouble(
                  columnX[column],
                  columnX[column + 1],
                  0.02 + 0.96 * random.nextDouble(),
                )!,
                ui.lerpDouble(
                  rowY[row],
                  rowY[row + 1],
                  0.02 + 0.96 * random.nextDouble(),
                )!,
              );
              final found = [
                for (final (i, area) in areas.indexed)
                  if (area.contains(at)) i,
              ];
              final reason = 'round $round, cell $column, $row: $corners';
              if (corners.any((value) => value.isNaN)) {
                expect(found, isEmpty, reason: reason);
                continue;
              }
              expect(found, hasLength(1), reason: reason);
              final area = found.single;
              expect(
                bounds[area] <= corners.reduce(math.max) &&
                    bounds[area + 1] > corners.reduce(math.min),
                isTrue,
                reason: reason,
              );
            }
          }
        }
      }
    }

    test('cover every place once', () {
      check(values: (random) => random.nextDouble() * 4 - 2, isEven: true);
    });

    test('also where values lie on a level exactly', () {
      check(values: (random) => random.nextInt(5) - 2.0, isEven: true);
    });

    test('and on a grid with rows and columns of any size', () {
      check(values: (random) => random.nextDouble() * 4 - 2, isEven: false);
    });

    test('but leave out what has no value', () {
      check(
        values: (random) =>
            random.nextInt(6) == 0 ? double.nan : random.nextDouble() * 4 - 2,
        isEven: true,
      );
    });
  });

  test('a grid on a log axis divides every decade evenly', () {
    final ctx = PlotRenderContext(
      ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: 1,
          xMax: 1e4,
          yMin: 1,
          yMax: 1e4,
          lockAspectRatio: false,
        ),
        scale: ScaleSpec.logLog,
      ),
      const PanZoom(),
      const Size(400, 400),
    );
    const span = AxisSpan(1, 1e4, scale: ScaleType.logarithmic);
    final grid = ContourGrid.of(
      ctx,
      SampledGrid(List.filled(25, 0), columns: 5, rows: 5, x: span, y: span),
      YAxisSide.left,
    );
    expect(
      [for (var i = 0; i < 5; i++) span.at(i / 4).round()],
      [1, 10, 100, 1000, 10000],
    );
    for (var i = 1; i < 5; i++) {
      expect(grid.columnX[i] - grid.columnX[i - 1], closeTo(100, 1e-6));
      expect(grid.rowY[i - 1] - grid.rowY[i], closeTo(100, 1e-6));
    }
    final wide = span.inflate(0.25);
    expect(wide.min, closeTo(0.1, 1e-9));
    expect(wide.max, closeTo(1e5, 1e-4));
  });
}
