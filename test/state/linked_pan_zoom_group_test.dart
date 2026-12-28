// Guard tests for LinkedPanZoomGroup. The group links plots
// through their PlotControllers, so these run against real attached plots.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Widget _plots(List<PlotController> controllers) => MaterialApp(
  home: Scaffold(
    body: Column(
      children: [
        for (final c in controllers)
          SizedBox(
            width: 300,
            height: 200,
            child: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              theme: PlotTheme.light(),
              controller: c,
            ),
          ),
      ],
    ),
  ),
);

void main() {
  group('LinkedPanZoomGroup', () {
    testWidgets('propagates X pan and zoom, leaves Y pan independent', (
      tester,
    ) async {
      final a = PlotController();
      final b = PlotController();
      await tester.pumpWidget(_plots([a, b]));
      await tester.pump();
      final group = LinkedPanZoomGroup();
      addTearDown(group.dispose);
      group
        ..add(a)
        ..add(b);

      a.mutatePanZoom((_) => const PanZoom(zoom: 2, panX: 0.1, panY: 0.2));
      await tester.pump();

      expect(b.panZoom.zoom, 2);
      expect(b.panZoom.panX, a.panZoom.panX);
      expect(b.panZoom.panY, 0, reason: 'Y pan is not linked by default');
    });

    testWidgets('links Y pan when asked, and does not bounce back', (
      tester,
    ) async {
      final a = PlotController();
      final b = PlotController();
      await tester.pumpWidget(_plots([a, b]));
      await tester.pump();
      final group = LinkedPanZoomGroup(linkPanY: true);
      addTearDown(group.dispose);
      group
        ..add(a)
        ..add(b);

      a.mutatePanZoom((_) => const PanZoom(panX: 0.1, panY: 0.2));
      await tester.pump();
      expect(b.panZoom, a.panZoom);

      var bNotifications = 0;
      b.signals.panZoom.addListener(() => bNotifications++);
      a.mutatePanZoom((current) => current);
      await tester.pump();
      expect(bNotifications, 0, reason: 'a no-op on a must not reach b');
    });

    testWidgets('remove and dispose detach listeners', (tester) async {
      final a = PlotController();
      final b = PlotController();
      await tester.pumpWidget(_plots([a, b]));
      await tester.pump();
      final group = LinkedPanZoomGroup();
      group
        ..add(a)
        ..add(b)
        ..remove(b);

      a.mutatePanZoom((_) => const PanZoom(panX: 0.1));
      await tester.pump();
      expect(b.panZoom, const PanZoom());

      group.dispose();
      a.mutatePanZoom((_) => const PanZoom(panX: 0.2));
      await tester.pump();
      expect(b.panZoom, const PanZoom());
      expect(() => group.add(b), throwsStateError);
    });

    testWidgets('a member that is not attached is skipped, not an error', (
      tester,
    ) async {
      final a = PlotController();
      final detached = PlotController();
      await tester.pumpWidget(_plots([a]));
      await tester.pump();
      final group = LinkedPanZoomGroup();
      addTearDown(group.dispose);
      group
        ..add(a)
        ..add(detached);

      expect(
        () => a.mutatePanZoom((_) => const PanZoom(zoom: 2)),
        returnsNormally,
      );
      expect(detached.panZoom, const PanZoom());
    });
  });
}
