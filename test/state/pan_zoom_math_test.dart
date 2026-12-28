import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/viewport_manager.dart';

/// Checks the calculation behind every gesture on all four kinds of scale, with
/// and without equal units.
void main() {
  final random = math.Random(3);
  double between(double min, double max) =>
      min + random.nextDouble() * (max - min);

  const log = ScaleType.logarithmic;
  const linear = ScaleType.linear;
  final setups = [
    for (final x in const [linear, log])
      for (final y in const [linear, log])
        for (final locked in const [true, false])
          (
            name: '${x.name} x, ${y.name} y${locked ? ', equal units' : ''}',
            config: ResolvedConfig(
              viewport: ViewportSpec(
                xMin: x == log ? 0.01 : -4,
                xMax: x == log ? 1000 : 12,
                yMin: y == log ? 1 : -1,
                yMax: y == log ? 1e6 : 2,
                lockAspectRatio: locked,
              ),
              scale: ScaleSpec(xScale: x, yScale: y),
            ),
          ),
  ];

  /// Expects [a] and [b] to be the same up to the rounding of a log axis.
  void expectSame(double a, double b, String reason) => expect(
    a,
    closeTo(b, 1e-9 * math.max(1, math.max(a.abs(), b.abs()))),
    reason: reason,
  );

  for (final (:name, :config) in setups) {
    group(name, () {
      late ViewportManager manager;
      setUp(() => manager = ViewportManager(config: config));
      tearDown(() => manager.dispose());

      test('what is under the finger stays there', () {
        for (var i = 0; i < 100; i++) {
          final size = Size(between(100, 900), between(100, 900));
          Offset place() =>
              Offset(between(0, size.width), between(0, size.height));
          final start = PanZoom(
            zoom: between(0.3, 10),
            panX: between(-1, 1),
            panY: between(-1, 1),
          );
          final from = place();
          final to = place();
          final before = PlotRenderContext(config, start, size);
          final after = PlotRenderContext(
            config,
            manager.moved(
              start,
              size,
              from: from,
              to: to,
              zoom: start.zoom * between(0.5, 2),
            ),
            size,
          );
          expectSame(before.unmapX(from.dx), after.unmapX(to.dx), 'x $i');
          expectSame(before.unmapY(from.dy), after.unmapY(to.dy), 'y $i');
        }
      });

      test('a region is shown whole and in the middle', () {
        for (var i = 0; i < 100; i++) {
          final size = Size(between(100, 900), between(100, 900));
          final now = PlotRenderContext(config, const PanZoom(), size);
          final region = Rect.fromLTWH(
            between(0, size.width * 0.6),
            between(0, size.height * 0.6),
            size.width * between(0.1, 0.4),
            size.height * between(0.1, 0.4),
          );
          final after = PlotRenderContext(
            config,
            manager.positionForRegion(
              xMin: now.unmapX(region.left),
              xMax: now.unmapX(region.right),
              yMin: now.unmapY(region.bottom),
              yMax: now.unmapY(region.top),
              canvasSize: size,
            ),
            size,
          );
          final shown = Rect.fromPoints(
            Offset(
              after.mapX(now.unmapX(region.left)),
              after.mapY(now.unmapY(region.top)),
            ),
            Offset(
              after.mapX(now.unmapX(region.right)),
              after.mapY(now.unmapY(region.bottom)),
            ),
          );
          final canvas = Offset.zero & size;
          expect((shown.center - canvas.center).distance, lessThan(1e-6));
          expect(canvas.inflate(1e-6).contains(shown.topLeft), isTrue);
          // One side touches the edge, the other can have room.
          expect(
            math.max(shown.width / canvas.width, shown.height / canvas.height),
            closeTo(1, 1e-6),
          );
        }
      });

      test('the view stays within reach', () {
        final far = PanZoom.clamp(
          const PanZoom(panX: 1e300, panY: -1e300, zoom: 1e9),
          config,
        );
        final ctx = PlotRenderContext(config, far, const Size(400, 300));
        for (final v in [
          ctx.xRange.min,
          ctx.xRange.max,
          ctx.yRange.min,
          ctx.yRange.max,
        ]) {
          expect(v.isFinite, isTrue);
        }
        expect(ctx.xRange.min, lessThan(ctx.xRange.max));
        expect(ctx.yRange.min, lessThan(ctx.yRange.max));
      });
    });
  }

  test('a canvas without a size leaves the view alone', () {
    final manager = ViewportManager(config: ResolvedConfig());
    addTearDown(manager.dispose);
    const start = PanZoom(zoom: 2, panX: 3);
    expect(
      manager.moved(
        start,
        Size.zero,
        from: Offset.zero,
        to: const Offset(5, 5),
      ),
      start,
    );
  });

  test('small turns of the wheel add up to a large one', () {
    final small = List.filled(10, wheelZoomFactor(10));
    expect(small.reduce((a, b) => a * b), closeTo(wheelZoomFactor(100), 1e-12));
    expect(wheelZoomFactor(-100), closeTo(1.2, 1e-12));
    expect(wheelZoomFactor(0), 1);
  });
}
