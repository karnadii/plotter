// Regression test for the "use after dispose" assertion that happened
// when a PlotController outlived a Plot widget mounted against it.
//
// When the host passes a controller via PlotWiring.controller, the
// controller's notifiers are shared with InteractionHandler. The handler
// must not dispose notifiers it does not own.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets(
    'controller-selectedSeries notifier survives Plot widget teardown',
    (tester) async {
      final controller = PlotController();

      Future<void> mountAndDispose() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                  controller: controller,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
        );
        await tester.pumpAndSettle();
      }

      await mountAndDispose();
      await mountAndDispose();

      expect(controller.selectedSeries, isEmpty);
    },
  );
}
