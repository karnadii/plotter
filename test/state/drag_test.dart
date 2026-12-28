import 'dart:math' as math;
import 'dart:ui' show Canvas, PictureRecorder;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/grid/grid_renderer.dart';
import 'package:plotter/src/state/drag_constraint.dart';

const _size = Size(400, 400);

PlotRenderContext _context(
  PlotGrid grid, {
  ScaleSpec scale = const ScaleSpec(),
  ViewportSpec view = const ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5),
}) => PlotRenderContext(
  ResolvedConfig(
    viewport: view,
    grid: grid,
    scale: scale,
    xAxis: const AxisStyle(step: 1),
    yAxis: const AxisStyle(step: 1),
  ),
  const PanZoom(),
  _size,
);

void main() {
  group('a dragged point', () {
    final ctx = _context(const CartesianGrid(showMinor: false));

    /// Where a point at (1, 1) goes when the pointer is at [pointer].
    Offset drag(
      Offset pointer, {
      DragMode mode = DragMode.free,
      DragSnapMode snap = DragSnapMode.off,
      Offset? onSeries,
      Offset? object,
      PlotRenderContext? on,
    }) => resolveDrag(
      on ?? ctx,
      DraggablePoint(xParam: 'a', yParam: 'b', dragMode: mode, snapMode: snap),
      cursor: (on ?? ctx).worldToCanvas(pointer),
      current: const Offset(1, 1),
      nearestOnSeries: () => onSeries,
      nearestObject: () => object,
    );

    Matcher near(Offset p) => predicate<Offset>(
      (actual) => (actual - p).distance < 1e-9,
      'is close to $p',
    );

    test('goes where its mode lets it', () {
      const pointer = Offset(2.3, 3.4);
      expect(drag(pointer), near(pointer));
      expect(
        drag(pointer, mode: DragMode.horizontal),
        near(const Offset(2.3, 1)),
      );
      expect(
        drag(pointer, mode: DragMode.vertical),
        near(const Offset(1, 3.4)),
      );
      const on = Offset(2, 3);
      for (final snap in DragSnapMode.values) {
        expect(
          drag(pointer, mode: DragMode.alongSeries, snap: snap, onSeries: on),
          on,
          reason: 'the grid never pulls it off its curve',
        );
      }
      expect(
        drag(pointer, mode: DragMode.alongSeries),
        const Offset(1, 1),
        reason: 'it stays when its series is gone',
      );
    });

    test('jumps to a crossing that is within 10 pixels', () {
      const snap = DragSnapMode.snapToGrid;
      expect(drag(const Offset(2.1, 2.9), snap: snap), const Offset(2, 3));
      const between = Offset(2.4, 3.4);
      expect(drag(between, snap: snap), near(between));
    });

    test('goes from crossing to crossing when it is locked', () {
      const snap = DragSnapMode.lockToGrid;
      expect(drag(const Offset(2.4, -3.7), snap: snap), const Offset(2, -4));
      expect(
        drag(const Offset(2.4, -3.7), snap: snap, mode: DragMode.horizontal),
        const Offset(2, 1),
      );
      expect(
        drag(const Offset(2.4, -3.7), snap: snap, mode: DragMode.vertical),
        const Offset(1, -4),
      );
    });

    test('takes a series before the grid in automatic mode', () {
      const snap = DragSnapMode.automatic;
      const pointer = Offset(2.1, 2.9);
      const near2 = Offset(2.15, 2.95);
      expect(drag(pointer, snap: snap, object: near2), near2);
      expect(
        drag(pointer, snap: snap, object: const Offset(4, 4)),
        const Offset(2, 3),
        reason: 'that series is too far away',
      );
      expect(drag(pointer, snap: snap), const Offset(2, 3));
      const between = Offset(2.45, 3.45);
      expect(drag(between, snap: snap), near(between));
    });

    test('moves freely where there is no grid', () {
      const pointer = Offset(2.05, 3.05);
      for (final snap in DragSnapMode.values) {
        expect(
          drag(pointer, snap: snap, on: _context(const NoGrid())),
          near(pointer),
        );
      }
    });

    test('snaps to the decades of a logarithmic axis', () {
      final log = _context(
        const CartesianGrid(showMinor: false),
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        view: const ViewportSpec(xMin: 1, xMax: 10000, yMin: -5, yMax: 5),
      );
      final got = drag(
        const Offset(80, 2.2),
        snap: DragSnapMode.lockToGrid,
        on: log,
      );
      expect(got.dx, closeTo(100, 1e-9));
      expect(got.dy, 2);
    });
  });

  group('the crossing next to a point', () {
    const wide = ViewportSpec(xMin: -6, xMax: 6, yMin: -3, yMax: 3);
    final grids = <String, PlotRenderContext>{
      'a square grid': _context(const CartesianGrid(showMinor: false)),
      'a square grid with minor lines': _context(const CartesianGrid()),
      'dots': _context(const DotGrid(dotRadius: 2)),
      'rings': _context(const PolarGrid(showMinor: false)),
      'rings with minor lines': _context(const PolarGrid()),
      'rings on unequal axes': _context(
        const PolarGrid(showMinor: false),
        view: wide,
      ),
      'triangles': _context(const IsometricGrid(showMinor: false)),
      'triangles with minor lines': _context(const IsometricGrid()),
      'flat triangles': _context(
        const IsometricGrid(showMinor: false, angle: 0, spacing: 1.5),
      ),
      'a logarithmic grid': _context(
        const CartesianGrid(),
        scale: const ScaleSpec(
          xScale: ScaleType.logarithmic,
          yScale: ScaleType.logarithmic,
        ),
        view: const ViewportSpec(xMin: 1, xMax: 1000, yMin: 1, yMax: 1000),
      ),
    };
    for (final MapEntry(key: name, value: ctx) in grids.entries) {
      test('is one that is drawn: $name', () async {
        final recorder = PictureRecorder();
        GridRenderer.drawGrid(Canvas(recorder), ctx);
        final image = await recorder.endRecording().toImage(400, 400);
        final pixels = (await image.toByteData())!;
        image.dispose();
        bool isInked(Offset at) {
          for (final dx in const [-1, 0, 1]) {
            for (final dy in const [-1, 0, 1]) {
              final x = (at.dx.floor() + dx).clamp(0, 399);
              final y = (at.dy.floor() + dy).clamp(0, 399);
              if (pixels.getUint8((y * 400 + x) * 4 + 3) > 0) return true;
            }
          }
          return false;
        }

        final random = math.Random(7);
        for (final withMinor in [
          false,
          if (name.contains('minor') || name.contains('log')) true,
        ]) {
          final grid = GridPoints(ctx, withMinor: withMinor);
          for (var i = 0; i < 40; i++) {
            // Away from the edges, where the nearest crossing can be outside.
            final pointer = Offset(
              ctx.dataRect.left + 60 + random.nextDouble() * 240,
              ctx.dataRect.top + 60 + random.nextDouble() * 240,
            );
            final crossing = grid.nearest(ctx.canvasToWorld(pointer))!;
            final at = ctx.worldToCanvas(crossing);
            expect(isInked(at), isTrue, reason: '$pointer to $at');
            // Snapping again changes nothing.
            final again = grid.nearest(crossing)!;
            expect((ctx.worldToCanvas(again) - at).distance, lessThan(1e-6));
          }
        }
      });
    }

    test('of triangles is the nearest of all', () {
      final ctx = _context(const IsometricGrid(spacing: 1, showMinor: false));
      final grid = GridPoints(ctx);
      final random = math.Random(3);
      Offset any() =>
          Offset(random.nextDouble() * 6 - 3, random.nextDouble() * 6 - 3);
      final crossings = {for (var i = 0; i < 2000; i++) grid.nearest(any())!};
      for (var i = 0; i < 100; i++) {
        final p = any();
        final distance = (grid.nearest(p)! - p).distance;
        for (final other in crossings) {
          expect(distance, lessThanOrEqualTo((other - p).distance + 1e-9));
        }
      }
    });

    test('is nothing for a position that is not a number', () {
      for (final ctx in grids.values) {
        expect(GridPoints(ctx).nearest(const Offset(double.nan, 1)), isNull);
      }
    });
  });

  group('in a plot', () {
    Future<Offset> dragTo(
      WidgetTester tester,
      Offset target, {
      PlotGrid grid = const CartesianGrid(),
      DragSnapMode snap = DragSnapMode.lockToGrid,
      bool snapToMinorGrid = false,
      List<PlotSeries> series = const [],
    }) async {
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 400,
              height: 400,
              child: Plot(
                controller: controller,
                spec: PlotSpec(series: series),
                viewport: const ViewportSpec(
                  xMin: -5,
                  xMax: 5,
                  yMin: -5,
                  yMax: 5,
                ),
                grid: grid,
                xAxis: const AxisStyle(step: 1),
                yAxis: const AxisStyle(step: 1),
                parameters: const PlotParameters({'px': 3, 'py': 0}),
                draggablePoints: [
                  DraggablePoint(
                    xParam: 'px',
                    yParam: 'py',
                    snapMode: snap,
                    snapToMinorGrid: snapToMinorGrid,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final ctx = _context(grid);
      final origin = tester.getTopLeft(find.byType(Plot));
      final start = ctx.worldToCanvas(const Offset(3, 0));
      await tester.dragFrom(
        origin + start,
        ctx.worldToCanvas(target) - start,
        touchSlopX: 0,
        touchSlopY: 0,
      );
      await tester.pumpAndSettle();
      return Offset(controller.parameters['px']!, controller.parameters['py']!);
    }

    testWidgets('a point follows the rings and the spokes', (tester) async {
      final got = await dragTo(
        tester,
        const Offset(2.9, 1.9),
        grid: const PolarGrid(radialLineCount: 12),
      );
      expect(got.direction, closeTo(math.pi / 6, 1e-9));
      expect(got.distance, closeTo(got.distance.roundToDouble(), 1e-9));
    });

    testWidgets('a point stops at minor lines when it is asked to', (
      tester,
    ) async {
      const target = Offset(1.55, 1.45);
      expect(await dragTo(tester, target), const Offset(2, 1));
      final fine = await dragTo(tester, target, snapToMinorGrid: true);
      expect((fine - target).distance, lessThan(0.15));
    });

    testWidgets('automatic mode follows a curve, but not a shape of its own', (
      tester,
    ) async {
      final onCurve = await dragTo(
        tester,
        const Offset(1.3, 1.6),
        snap: DragSnapMode.automatic,
        series: [FunctionSeries(expression: 'x^2')],
      );
      expect(onCurve.dy, closeTo(onCurve.dx * onCurve.dx, 0.02));

      final free = await dragTo(
        tester,
        const Offset(1.4, 1.6),
        snap: DragSnapMode.automatic,
        series: [
          CircleSeries(center: PlotPoint.zero, radius: 'sqrt(px^2 + py^2)'),
        ],
      );
      expect(free.dx, closeTo(1.4, 0.03));
      expect(free.dy, closeTo(1.6, 0.03));
    });
  });

  test('a draggable point keeps its settings in a copy', () {
    const base = DraggablePoint(xParam: 'a', yParam: 'b');
    expect(base.dragMode, DragMode.free);
    expect(base.snapMode, DragSnapMode.off);
    expect(base.snapToMinorGrid, isFalse);
    final changed = base.copyWith(
      dragMode: DragMode.alongSeries,
      snapMode: DragSnapMode.snapToGrid,
      snapToMinorGrid: true,
      seriesId: 'f',
      labelAnchor: LabelAnchor.right,
      label: 'P',
    );
    expect(changed, isNot(base));
    expect(changed.copyWith(), changed);
    expect(changed.copyWith(clearLabel: true).label, isNull);
    expect(changed.copyWith(clearSeriesId: true).seriesId, isNull);
  });
}
