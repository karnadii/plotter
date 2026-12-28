import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/dependent_geometry_page.dart';

void main() {
  testWidgets('dragging a point moves every figure built from it', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: DependentGeometryPage()));
    await tester.pumpAndSettle();
    expect(find.text('Dependent Geometry'), findsWidgets);

    final plot = find.byType(Plot);
    expect(plot, findsOneWidget);
    final widget = tester.widget<Plot>(plot);
    final controller = widget.controller!;
    PlotFrame frame() => controller.frame!;
    SampledCircleSeries circle() =>
        frame().series.whereType<SampledCircleSeries>().single;
    SampledPolygonSeries polygon() =>
        frame().series.whereType<SampledPolygonSeries>().single;

    expect(widget.draggablePoints.map((d) => d.label), const <String>[
      'A',
      'B',
      'C',
    ]);
    expect(polygon().vertices, const [
      Offset(-3, -1),
      Offset(3, -1),
      Offset(0, 3),
    ]);

    final before = circle();
    expect(before.isDefined, isTrue);
    expect(before.center, const Offset(-3, -1));

    // Where A = (-3, -1) is on screen: map it through the bounds the plot is
    // actually showing (aspect lock included) and the theme's padding.
    final size = tester.getSize(plot);
    final ctx = PlotRenderContext(
      ResolvedConfig(
        viewport: controller.renderedBounds,
        theme: PlotTheme.fromThemeData(Theme.of(tester.element(plot))),
      ),
      const PanZoom(),
      size,
    );
    final start = tester.getTopLeft(plot) + Offset(ctx.mapX(-3), ctx.mapY(-1));
    await tester.dragFrom(start, const Offset(60, -40));
    await tester.pumpAndSettle();

    final after = circle();
    expect(after.center, isNot(before.center), reason: 'the circle followed A');
    expect(
      after.radius,
      isNot(before.radius),
      reason: 'and its radius |AB| changed',
    );

    // Drag C = (0, 3) and confirm the 3rd triangle vertex moves with it (not stuck at e ≈ 2.718).
    final beforeC = polygon().vertices[2];
    final startC = tester.getTopLeft(plot) + Offset(ctx.mapX(0), ctx.mapY(3));
    await tester.dragFrom(startC, const Offset(60, -20));
    await tester.pumpAndSettle();
    expect(polygon().vertices[2], isNot(beforeC));
    expect(tester.takeException(), isNull);
  });
}
