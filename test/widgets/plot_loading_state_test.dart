import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('first-frame loading state', () {
    testWidgets(
      'interactive Plot shows loading until its first frame arrives',
      (tester) async {
        final sampler = _DelayedSampler();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                  sampler: sampler,
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(const ValueKey('plot-sampling-indicator')), findsOne);
        expect(sampler.calls, 1);

        sampler.complete();
        await tester.pump();

        expect(
          find.byKey(const ValueKey('plot-sampling-indicator')),
          findsNothing,
        );
      },
    );

    testWidgets('StaticPlot shows loading until its first frame arrives', (
      tester,
    ) async {
      final sampler = _DelayedSampler();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: StaticPlot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                sampler: sampler,
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('plot-sampling-indicator')), findsOne);

      sampler.complete();
      await tester.pump();

      expect(
        find.byKey(const ValueKey('plot-sampling-indicator')),
        findsNothing,
      );
    });
  });
}

class _DelayedSampler implements PlotSampler {
  final _completer = Completer<PlotFrame>();
  var calls = 0;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    calls++;
    return _completer.future;
  }

  void complete() =>
      _completer.complete(const PlotFrame(series: [], revision: 1));
}
