import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

class _StallAfterFit implements PlotSampler {
  _StallAfterFit(this._inner);

  final PlotSampler _inner;
  bool stall = false;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    if (stall) return Completer<PlotFrame>().future;
    return _inner.sample(request);
  }
}

void main() {
  // Regression (device: `plot(cos(101*theta))` and a parametric rose):
  // the first sample fits, then a later publish resets the resolved
  // viewport to the ±10 base window and the stale frame paints tiny at the
  // origin. A spec change asks for another fit;
  // a second publish arriving before that (slow) resample must keep the
  // previous fitted viewport.
  testWidgets('a publish while a refit is pending keeps the fitted viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final sampler = _StallAfterFit(SyncExpressionSampler());
    final controller = PlotController();

    PlotSpec spec(Color color) => PlotSpec(
      series: [
        PolarSeries.family(
          rExpressions: const ['cos(101 * theta)'],
          style: SeriesStyle(color: color),
        ),
      ],
    );

    Widget app(PlotSpec spec) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 600,
          height: 400,
          child: Plot(
            key: const ValueKey('plot'),
            spec: spec,
            sampler: sampler,
            viewport: const ViewportSpec(),
            controller: controller,
          ),
        ),
      ),
    );

    await tester.pumpWidget(app(spec(const Color(0xFFFF0000))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final fitted = controller.renderedBounds;
    expect(fitted.xMax, lessThan(2), reason: 'initial fit');

    // A slow resample is in flight when the next two publishes land. The
    // stale frame must keep painting against the fitted viewport, never the
    // base bounds.
    sampler.stall = true;
    await tester.pumpWidget(app(spec(const Color(0xFF00FF00))));
    await tester.pump();
    expect(controller.renderedBounds.xMax, lessThan(2), reason: 'first swap');

    await tester.pumpWidget(app(spec(const Color(0xFF0000FF))));
    await tester.pump();
    expect(
      controller.renderedBounds.xMax,
      lessThan(2),
      reason:
          'a second publish while the refit is still pending must not '
          'regress the viewport to the base bounds',
    );

    controller.dispose();
  });
}
