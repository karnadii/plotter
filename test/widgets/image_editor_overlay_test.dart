import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/image_editor_overlay.dart';

/// Smoke tests for the [ImageEditorOverlay] body. The translate-only
/// handle: a `GestureDetector` over the image rect converts drag
/// deltas back to math-space via the render context and forwards
/// them to the widget-level `Plot.onImagePositionChanged` callback.
void main() {
  group('ImageEditorOverlay', () {
    testWidgets('renders a body per interactive ImageSeries', (tester) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      final img = ImageSeries(
        center: PlotPoint.at(0, 0),
        width: 0.5,
        height: 0.5,
        interactive: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ImageEditorOverlay(interactiveImages: [img], ctx: ctx),
          ),
        ),
      );

      expect(find.byType(ImageEditorOverlay), findsOneWidget);
      expect(find.byType(GestureDetector), findsWidgets);
    });

    testWidgets('non-interactive images produce no overlay', (tester) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ImageEditorOverlay(
              interactiveImages: [
                ImageSeries(
                  center: PlotPoint.at(0, 0),
                  width: 0.5,
                  height: 0.5,
                ),
              ],
              ctx: ctx,
            ),
          ),
        ),
      );

      expect(find.byType(ImageEditorOverlay), findsOneWidget);
    });

    testWidgets('onImagePositionChanged fires with new math-space center', (
      tester,
    ) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      Offset? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ImageEditorOverlay(
              interactiveImages: [
                ImageSeries(
                  center: PlotPoint.at(0, 0),
                  width: 0.4,
                  height: 0.4,
                  interactive: true,
                ),
              ],
              ctx: ctx,
              onPositionChanged: (series, newCenter) {
                captured = newCenter;
              },
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(const Offset(200, 150));
      await gesture.moveBy(const Offset(40, -20));
      await gesture.up();
      await tester.pump();

      expect(captured, isNotNull);
      // Exact inverse projections: the center follows the pointer
      // through unmap, so padding and axis clamping cancel exactly.
      final expectedX = ctx.unmapX(ctx.mapX(0) + 40);
      final expectedY = ctx.unmapYForAxis(
        ctx.mapYForAxis(0, YAxisSide.left) - 20,
        YAxisSide.left,
      );
      expect(captured!.dx, closeTo(expectedX, 1e-9));
      expect(captured!.dy, closeTo(expectedY, 1e-9));
    });

    testWidgets('center tracks the pointer across events without a rebuild', (
      tester,
    ) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(400, 300),
      );

      // The host never rebuilds between events (the overlay keeps the same
      // series center), as happens when pan events outpace resampling.
      Offset? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ImageEditorOverlay(
              interactiveImages: [
                ImageSeries(
                  center: PlotPoint.at(0, 0),
                  width: 0.4,
                  height: 0.4,
                  interactive: true,
                ),
              ],
              ctx: ctx,
              onPositionChanged: (series, newCenter) => captured = newCenter,
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(const Offset(200, 150));
      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(const Offset(10, 5));
      }
      await gesture.up();
      await tester.pump();

      // Total pointer travel (40, 20) must be reflected, not just the last
      // 10 px step.
      expect(captured, isNotNull);
      expect(captured!.dx, closeTo(ctx.unmapX(ctx.mapX(0) + 40), 1e-9));
      expect(
        captured!.dy,
        closeTo(
          ctx.unmapYForAxis(
            ctx.mapYForAxis(0, YAxisSide.left) + 20,
            YAxisSide.left,
          ),
          1e-9,
        ),
      );
    });

    testWidgets(
      'Plot with autoFit: true moves interactive ImageSeries 1:1 without panning viewport',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(600, 600));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final controller = PlotController();
        addTearDown(controller.dispose);
        var center = Offset.zero;
        late StateSetter rebuildHost;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  rebuildHost = setState;
                  return SizedBox(
                    width: 600,
                    height: 600,
                    child: Plot(
                      controller: controller,
                      viewport: const ViewportSpec(
                        xMin: -5,
                        xMax: 5,
                        yMin: -5,
                        yMax: 5,
                      ),
                      spec: PlotSpec(
                        series: [
                          ImageSeries(
                            center: PlotPoint.at(center.dx, center.dy),
                            width: 4,
                            height: 4,
                            interactive: true,
                          ),
                        ],
                      ),
                      onImagePositionChanged: (_, next) {
                        rebuildHost(() => center = next);
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final initialBounds = controller.renderedBounds;
        expect(controller.panZoom, const PanZoom());

        final ctx = PlotRenderContext(
          ResolvedConfig(viewport: initialBounds),
          const PanZoom(),
          const Size(600, 600),
        );
        final startScreen = Offset(ctx.mapX(0), ctx.mapY(0));
        final gesture = await tester.startGesture(startScreen);
        for (var i = 0; i < 5; i++) {
          await gesture.moveBy(const Offset(12, -8));
          await tester.pump();
        }
        await gesture.up();
        await tester.pumpAndSettle();

        // Viewport must stay put — only the image moves.
        expect(controller.panZoom, const PanZoom());
        expect(controller.renderedBounds, initialBounds);

        // Total pointer delta is (60, -40) px; final world center is 1:1.
        expect(center.dx, closeTo(ctx.unmapX(startScreen.dx + 60), 1e-6));
        expect(center.dy, closeTo(ctx.unmapY(startScreen.dy - 40), 1e-6));

        // Dragging outside the image body still pans the viewport normally.
        await tester.dragFrom(const Offset(15, 15), const Offset(50, 0));
        await tester.pumpAndSettle();
        expect(controller.panZoom.panX, isNot(0.0));
      },
    );

    group('log/rotation parity', () {
      ResolvedConfig logConfig() => ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: 1,
          xMax: 1000,
          yMin: -1,
          yMax: 1,
          lockAspectRatio: false,
        ),
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
      );

      testWidgets('body dims use renderer edge math on log-x', (tester) async {
        final config = logConfig();
        const viewport = PanZoom();
        final ctx = PlotRenderContext(config, viewport, const Size(400, 300));
        final series = ImageSeries(
          center: PlotPoint.at(100, 0),
          width: 50,
          height: 0.5,
          interactive: true,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ImageEditorOverlay(interactiveImages: [series], ctx: ctx),
            ),
          ),
        );

        final positioned = tester.widget<Positioned>(
          find.descendant(
            of: find.byType(ImageEditorOverlay),
            matching: find.byType(Positioned),
          ),
        );
        // Renderer edge math: |mapX(x ± w/2)|, not |mapX(x + w) - mapX(x)|.
        final expectedW = (ctx.mapX(125) - ctx.mapX(75)).abs();
        final legacyW = (ctx.mapX(150) - ctx.mapX(100)).abs();
        expect(
          (expectedW - legacyW).abs(),
          greaterThan(1.0),
          reason: 'log scale must discriminate old vs new math',
        );
        expect(positioned.width, closeTo(expectedW, 1e-9));
        expect(
          positioned.height,
          closeTo(
            (ctx.mapYForAxis(-0.25, YAxisSide.left) -
                    ctx.mapYForAxis(0.25, YAxisSide.left))
                .abs(),
            1e-9,
          ),
        );
      });

      testWidgets('rotated body carries the series rotation', (tester) async {
        final config = logConfig();
        const viewport = PanZoom();
        final ctx = PlotRenderContext(config, viewport, const Size(400, 300));
        final series = ImageSeries(
          center: PlotPoint.at(100, 0),
          width: 50,
          height: 0.5,
          rotation: 0.5,
          interactive: true,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ImageEditorOverlay(interactiveImages: [series], ctx: ctx),
            ),
          ),
        );

        final rotate = tester.widget<Transform>(
          find.descendant(
            of: find.byType(ImageEditorOverlay),
            matching: find.byType(Transform),
          ),
        );
        // Transform.rotate(angle) builds Matrix4.rotationZ(angle):
        // entry(0,0) = cos, entry(1,0) = sin.
        final m = rotate.transform;
        expect(m.entry(0, 0), closeTo(math.cos(0.5), 1e-9));
        expect(m.entry(1, 0), closeTo(math.sin(0.5), 1e-9));
      });

      testWidgets('drag on log-x reports unmap-based center', (tester) async {
        final config = logConfig();
        const viewport = PanZoom();
        final ctx = PlotRenderContext(config, viewport, const Size(400, 300));
        Offset? captured;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ImageEditorOverlay(
                interactiveImages: [
                  ImageSeries(
                    center: PlotPoint.at(100, 0),
                    width: 50,
                    height: 0.5,
                    interactive: true,
                  ),
                ],
                ctx: ctx,
                onPositionChanged: (series, newCenter) {
                  captured = newCenter;
                },
              ),
            ),
          ),
        );

        final cx = ctx.mapX(100);
        final cy = ctx.mapYForAxis(0, YAxisSide.left);
        final gesture = await tester.startGesture(Offset(cx, cy));
        await gesture.moveBy(const Offset(40, -20));
        await gesture.up();
        await tester.pump();

        expect(captured, isNotNull);
        expect(captured!.dx, closeTo(ctx.unmapX(cx + 40), 1e-9));
        expect(
          captured!.dy,
          closeTo(ctx.unmapYForAxis(cy - 20, YAxisSide.left), 1e-9),
        );
        // The legacy worldRange formula gives a wildly different
        // answer here — the test would pass vacuously otherwise.
        final legacyX = 100 + 40 * (ctx.worldRangeX / ctx.size.width);
        expect((captured!.dx - legacyX).abs(), greaterThan(1.0));
      });
    });
  });

  group('ImageSeries.interactive', () {
    test('null defaults; props length matches', () {
      final s = ImageSeries(center: PlotPoint.at(0, 0), width: 1, height: 1);
      expect(s.interactive, isFalse);
      expect(s.props.length, 13);
    });

    test('copyWith returns a new series with updated center', () {
      final s = ImageSeries(center: PlotPoint.at(1, 2), width: 1, height: 1);
      final s2 = s.copyWith(center: PlotPoint.at(5, 6));
      expect(s2.center.literalOffset, const Offset(5, 6));
      expect(s2.width, 1);
      expect(s2.height, 1);
    });
  });
}
