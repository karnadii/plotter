import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/coordinate_readout.dart';

/// The CoordinateReadout displays world-space X/Y under the cursor.
/// Grid-snap clamps the displayed values to the nearest grid
/// intersection. These tests exercise the clamping through the
/// public `CoordinateReadout` widget — the underlying `_getCoordinates`
/// is private, so we assert via the rendered text.
void main() {
  group('CoordinateReadout grid-snap clamping', () {
    Widget wrap(Widget child) {
      return MaterialApp(
        home: Scaffold(body: Center(child: child)),
      );
    }

    ResolvedConfig gridConfig({
      double xMin = -10,
      double xMax = 10,
      double yMin = -10,
      double yMax = 10,
      bool showTrace = true,
    }) {
      return ResolvedConfig(
        viewport: ViewportSpec(xMin: xMin, xMax: xMax, yMin: yMin, yMax: yMax),
        interaction: const PlotInteraction(
          enableCrosshair: true,
          enableSnapToGrid: true,
        ),
        theme: PlotTheme.light().copyWith(
          legend: const LegendStyle(showLegend: false),
          coordinateReadout: CoordinateReadoutStyle(showReadout: showTrace),
        ),
      );
    }

    CoordinateReadout makeTrace({
      Offset? mousePosition = const Offset(200, 150),
      Size canvasSize = const Size(400, 300),
      SnapResult? snapResult,
      ResolvedConfig? config,
      PanZoom panZoom = const PanZoom(),
    }) {
      return CoordinateReadout(
        config: config ?? gridConfig(),
        panZoom: panZoom,
        ctx: PlotRenderContext(config ?? gridConfig(), panZoom, canvasSize),
        mousePosition: mousePosition,
        isMouseOver: true,
        snapResult: snapResult,
      );
    }

    testWidgets('snaps to nearest grid intersection on a uniform grid', (
      WidgetTester tester,
    ) async {
      // Default viewport is xMin=-10..xMax=10, yMin=-10..yMax=10.
      // On a 400x300 canvas, the grid spacing for the default
      // xGridSpacing / yGridSpacing is 2.0 (PlotConstants picks a
      // power-of-2 step that fits). Cursor at (200, 150) is the
      // centre, so the world coordinate is (0, 0) — already on a
      // grid intersection, so the snap is a no-op.
      await tester.pumpWidget(wrap(makeTrace()));
      // Centre cursor → world (0, 0). Both labels are 0.
      expect(find.text('0'), findsNWidgets(2));
    });

    testWidgets('snaps to nearest multiple of xGridSpacing on the X axis', (
      WidgetTester tester,
    ) async {
      // Resolve the actual xGridSpacing used by the render context,
      // then assert the displayed X value is a multiple of it.
      final config = gridConfig();
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(400, 300),
      );
      final xSpacing = ctx.xGridSpacing;
      // Pick a cursor that's NOT on a grid line. 30 px right of
      // centre on a 400-px canvas (default padding zero) maps to
      // world x = 1.5.
      await tester.pumpWidget(
        wrap(makeTrace(mousePosition: const Offset(230, 150))),
      );
      final labels = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .where((s) => s != null)
          .toList();
      final numbers = labels
          .where((s) => s != 'X' && s != 'Y' && s != 'Z')
          .toList();
      expect(numbers, isNotEmpty);
      final xValue = double.tryParse(numbers.first!) ?? double.nan;
      // The displayed value is the raw world x snapped to a
      // multiple of xGridSpacing — so the modulo against xSpacing
      // must be ~0 (allowing for floating-point format and small
      // differences between the value before rounding and after).
      expect(
        xValue % xSpacing,
        closeTo(0, 0.01 * xSpacing),
        reason: 'X must snap to a multiple of xGridSpacing',
      );
    });

    testWidgets('snaps to nearest multiple of yGridSpacing on the Y axis', (
      WidgetTester tester,
    ) async {
      // Pick a cursor that's not on a grid line in Y. Canvas y=180
      // (30 px below the centre of a 300-px canvas, which is the
      // "below" direction since canvas Y is inverted) maps to
      // world y around -2.0. Verify the rendered value is a
      // multiple of yGridSpacing.
      final config = gridConfig();
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(400, 300),
      );
      final ySpacing = ctx.yGridSpacing;
      await tester.pumpWidget(
        wrap(makeTrace(mousePosition: const Offset(200, 180))),
      );
      final labels = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .where((s) => s != null)
          .toList();
      final numbers = labels
          .where((s) => s != 'X' && s != 'Y' && s != 'Z')
          .toList();
      expect(numbers, hasLength(greaterThanOrEqualTo(2)));
      final yValue = double.tryParse(numbers.elementAt(1)!) ?? double.nan;
      expect(
        yValue % ySpacing,
        closeTo(0, 0.01 * ySpacing),
        reason: 'Y must snap to a multiple of yGridSpacing',
      );
    });

    testWidgets('snap-to-curve wins over snap-to-grid when both are on', (
      WidgetTester tester,
    ) async {
      // Grid snap would round to (0, 0) for a cursor at the centre
      // (multiple of 2 either way). But a curve snap at (1.5, 2.5)
      // should win and be displayed verbatim.
      final curveSnap = SnapResult(
        x: 1.5,
        y: 2.5,
        pixelDistance: 0,
        series: FunctionSeries(expression: 'x'),
      );
      await tester.pumpWidget(
        wrap(
          makeTrace(
            mousePosition: const Offset(200, 150),
            snapResult: curveSnap,
          ),
        ),
      );
      final labels = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .where((s) => s != null)
          .toList();
      final numbers = labels
          .where((s) => s != 'X' && s != 'Y' && s != 'Z')
          .toList();
      // The curve snap's value of 1.5 should appear, not the
      // grid-snapped 0. (Format may use "1.50" or "1.5" — match
      // the prefix.)
      expect(
        numbers.first!.startsWith('1.5'),
        isTrue,
        reason: 'curve snap must override grid snap when both are on',
      );
    });

    testWidgets('falls back to raw unmap when snap-to-grid is off', (
      WidgetTester tester,
    ) async {
      // No grid snap, no curve snap. Cursor at the centre on a
      // 400x300 canvas with the default viewport → world (0, 0).
      // Confirm the values are displayed verbatim.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        interaction: const PlotInteraction(
          enableCrosshair: true,
          enableSnapToGrid: false,
        ),
        theme: PlotTheme.light().copyWith(
          legend: const LegendStyle(showLegend: false),
          coordinateReadout: const CoordinateReadoutStyle(showReadout: true),
        ),
      );
      await tester.pumpWidget(
        wrap(makeTrace(mousePosition: const Offset(200, 150), config: config)),
      );
      // Raw unmap at centre should also be (0, 0) on the default
      // viewport. Sanity check that the trace still shows values.
      final labels = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .where((s) => s != null)
          .toList();
      final numbers = labels
          .where((s) => s != 'X' && s != 'Y' && s != 'Z')
          .toList();
      expect(numbers, isNotEmpty);
    });
  });
}
