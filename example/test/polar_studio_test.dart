import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/polar_studio_page.dart';

void main() {
  Future<void> pumpPage(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: PolarStudioPage()));
    await tester.pumpAndSettle();
    expect(find.text('Polar Studio'), findsOneWidget);
    expect(find.byType(Plot), findsOneWidget);
  }

  Plot currentPlot(WidgetTester tester) =>
      find.byType(Plot).evaluate().single.widget as Plot;

  testWidgets('angle unit and label density controls reconfigure the plot', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(currentPlot(tester).scale?.angleUnit, AngleUnit.radians);
    expect((currentPlot(tester).grid as PolarGrid).angleLabelStep, 30);

    await tester.tap(find.widgetWithText(ChoiceChip, 'DMS'));
    await tester.pumpAndSettle();
    expect(
      currentPlot(tester).scale?.angleUnit,
      AngleUnit.degreesMinutesSeconds,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, '45°'));
    await tester.pumpAndSettle();
    expect((currentPlot(tester).grid as PolarGrid).angleLabelStep, 45);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Off').first);
    await tester.pumpAndSettle();
    expect((currentPlot(tester).grid as PolarGrid).showAngleLabels, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('point capture control reconfigures the draggable point', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(
      currentPlot(tester).draggablePoints.single.snapMode,
      DragSnapMode.off,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'Fixed'));
    await tester.pumpAndSettle();
    expect(
      currentPlot(tester).draggablePoints.single.snapMode,
      DragSnapMode.lockToGrid,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'Auto'));
    await tester.pumpAndSettle();
    expect(
      currentPlot(tester).draggablePoints.single.snapMode,
      DragSnapMode.automatic,
    );
    expect(find.byKey(const Key('polar-studio-params')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'dragging handle P keeps petal tip attached and supports polar snap',
    (tester) async {
      await pumpPage(tester);
      final plotFinder = find.byType(Plot);
      final widget = tester.widget<Plot>(plotFinder);
      final controller = widget.controller!;

      expect(widget.draggablePoints.single.xParam, 'px');
      expect(widget.draggablePoints.single.yParam, 'py');
      expect(widget.draggablePoints.single.label, 'P');

      // Select Fixed (lockToGrid) capture mode so polar ring-spoke snapping activates.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Fixed'));
      await tester.pumpAndSettle();

      final size = tester.getSize(plotFinder);
      final ctx = PlotRenderContext(
        ResolvedConfig(
          viewport: controller.renderedBounds,
          theme: PlotTheme.fromThemeData(Theme.of(tester.element(plotFinder))),
        ),
        const PanZoom(),
        size,
      );
      final start =
          tester.getTopLeft(plotFinder) + Offset(ctx.mapX(4.0), ctx.mapY(0.0));
      final dragTarget =
          tester.getTopLeft(plotFinder) + Offset(ctx.mapX(2.8), ctx.mapY(1.8));
      await tester.dragFrom(start, dragTarget - start);
      await tester.pumpAndSettle();

      final px = controller.parameters['px']!;
      final py = controller.parameters['py']!;
      final radius = math.sqrt(px * px + py * py);
      final phi = math.atan2(py, px);
      expect(radius, greaterThan(0));
      expect(phi.abs(), greaterThan(0.1));

      // Snapped angle aligns with a 30-degree spoke (PolarGrid default radialLineCount = 12).
      final spokeIndex = (phi / (math.pi / 6)).round();
      expect(phi, closeTo(spokeIndex * (math.pi / 6), 1e-9));

      // Rose rExpression evaluates to R right at theta = phi (normalized to `x`),
      // and the sampled rose curve passes through (px, py) after the drag.
      final expr =
          (tester.widget<Plot>(plotFinder).spec.series.single as PolarSeries)
              .rExpressions!
              .single;
      final evaluated = MathParser().evaluate(expr, phi, {'px': px, 'py': py});
      expect(evaluated, closeTo(radius, 1e-6));

      final curve =
          (controller.frame!.series.single as SampledCurveSeries).curve;
      final minDist = curve.points.fold<double>(
        double.infinity,
        (best, pt) => math.min(
          best,
          math.sqrt((pt.x - px) * (pt.x - px) + (pt.y - py) * (pt.y - py)),
        ),
      );
      expect(minDist, lessThan(0.05));

      // Readout updates to live (R, φ).
      final readout = tester.widget<Text>(
        find.byKey(const Key('polar-studio-params')),
      );
      expect(readout.data, startsWith('R = ${radius.toStringAsFixed(2)}'));
      expect(tester.takeException(), isNull);
    },
  );
}
