// Regression: a host viewport listener that writes a TextEditingController
// must not trigger "setState() during build" when Plot changes bounds in
// didUpdateWidget.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('viewport listener writing a controller survives bounds change', (
    WidgetTester tester,
  ) async {
    final controller = PlotController();
    final hostController = TextEditingController();
    addTearDown(controller.dispose);
    addTearDown(hostController.dispose);

    double xMin = -10;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return Column(
              children: [
                AnimatedBuilder(
                  animation: hostController,
                  builder: (context, _) => Text(hostController.text),
                ),
                SizedBox(
                  width: 400,
                  height: 300,
                  child: Plot(
                    spec: PlotSpec(series: const []),
                    viewport: ViewportSpec(
                      xMin: xMin,
                      xMax: 10,
                      yMin: -10,
                      yMax: 10,
                    ),
                    controller: controller,
                  ),
                ),
                ElevatedButton(
                  onPressed: () => setState(() => xMin = -5),
                  child: const Text('change'),
                ),
              ],
            );
          },
        ),
      ),
    );

    controller.signals.panZoom.addListener(() {
      // Mirrors the example's pattern: controller write from a notifier.
      // Legal only because the library defers notification out of build.
      hostController.text = controller.renderedBounds.xMin.toStringAsFixed(2);
    });

    // Pan first so the viewport is non-identity; the bounds change below
    // then resets it to identity — a real change that notifies listeners
    // (the exact scenario from the reported build-phase crash).
    controller.mutatePanZoom((v) => v.copyWith(panX: 3));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('change'));
    await tester.pump();
    await tester.pump();

    // No build-phase error, and the listener received the reset bounds
    // (aspect-lock adjusts the exact number, so just assert it updated
    // away from the panned value).
    expect(tester.takeException(), isNull);
    expect(hostController.text, isNot('-13.33'));
    expect(hostController.text, isNotEmpty);
  });
}
