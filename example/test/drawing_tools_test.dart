import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter_example/pages/drawing_tools_page.dart';

void main() {
  testWidgets('draws a segment and a circle, and moves a shape', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: DrawingToolsPage()));
    await tester.pumpAndSettle();

    final plot = find.byType(Plot);
    PlotController controller() => tester.widget<Plot>(plot).controller!;
    List<PlotSeries> shapes() => tester.widget<Plot>(plot).spec.series;
    Future<void> drag(Offset from, Offset to) async {
      final origin = tester.getTopLeft(plot);
      final finger = await tester.startGesture(
        origin + controller().worldToCanvas(from),
      );
      await finger.moveBy(const Offset(30, 0));
      await finger.moveTo(origin + controller().worldToCanvas(to));
      await finger.up();
      await tester.pumpAndSettle();
    }

    await drag(const Offset(-2, 1.03), const Offset(0.98, 3));
    final segment = shapes().last as SegmentSeries;
    expect(segment.start.literalOffset, const Offset(-2, 1));
    expect(segment.end.literalOffset, const Offset(1, 3));

    await tester.tap(find.text('Circle'));
    await tester.pumpAndSettle();
    await drag(const Offset(-3, -3), const Offset(-2, -3));
    final circle = shapes().last as CircleSeries;
    expect(circle.center.literalOffset, const Offset(-3, -3));
    expect(circle.radius, '1.0');
    expect(shapes(), hasLength(4));

    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    await drag(const Offset(-3, -3), const Offset(-1, -2));
    expect(
      (shapes().last as CircleSeries).center.literalOffset,
      const Offset(-1, -2),
    );

    // Tapped as well, the segment goes along, and so does what happens next.
    await tester.tapAt(
      tester.getTopLeft(plot) + controller().worldToCanvas(const Offset(0, 1)),
    );
    await tester.pumpAndSettle();
    expect(controller().selectedSeries, hasLength(2));
    await drag(const Offset(-1, -2), const Offset(0, -2));
    expect(
      (shapes().last as CircleSeries).center.literalOffset,
      const Offset(0, -2),
    );
    await tester.tap(find.byTooltip('Copy'));
    await tester.pumpAndSettle();
    expect(shapes(), hasLength(6));
    expect(find.text('2 selected'), findsOne);
    await tester.tap(find.byTooltip('Turn around the origin'));
    await tester.pumpAndSettle();
    // From (0.5, -2.5), where the copy was put.
    expect(
      (shapes().last as CircleSeries).center.literalOffset,
      const Offset(2.5, 0.5),
    );
    await tester.tap(find.byTooltip('Mirror in the y axis'));
    await tester.pumpAndSettle();
    expect(
      (shapes().last as CircleSeries).center.literalOffset,
      const Offset(-2.5, 0.5),
    );
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(shapes(), hasLength(4));
    expect(find.text('0 selected'), findsOne);

    final before = controller().panZoom;
    await drag(const Offset(3, 3), const Offset(4, 3));
    expect(
      controller().panZoom,
      isNot(before),
      reason: 'nothing to move there',
    );
    expect(shapes(), hasLength(4));

    // An arch, drawn by hand.
    await tester.tap(find.text('Curve'));
    await tester.pumpAndSettle();
    Offset arch(double t) => Offset(-3 + 5 * t, -2 + 12 * t * (1 - t));
    final origin = tester.getTopLeft(plot);
    final finger = await tester.startGesture(
      origin + controller().worldToCanvas(arch(0)),
    );
    for (var i = 1; i <= 40; i++) {
      final wobble = Offset(0, i.isEven ? 1 : -1);
      await finger.moveTo(
        origin + controller().worldToCanvas(arch(i / 40)) + wobble,
      );
    }
    await tester.pump();
    expect(shapes().last, isA<PolygonSeries>());
    await finger.up();
    await tester.pumpAndSettle();
    final curve = shapes().last as BezierSeries;
    expect(shapes(), hasLength(5));
    expect(curve.points, hasLength(4));
    expect(
      (curve.points.last.literalOffset! - arch(1)).distance,
      lessThan(0.05),
    );
    final top = controller().worldToCanvas(arch(0.5));
    expect(controller().hitTest(top)?.series, curve);
  });
}
