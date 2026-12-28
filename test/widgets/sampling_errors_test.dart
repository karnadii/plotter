import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

class _CollisionSeries extends PlotSeries {
  _CollisionSeries(this.value);
  final int value;

  // Intentionally collide distinct values to exercise hash-only cache bugs.
  // Equatable's inherited equality remains correct.
  @override
  // ignore: hash_and_equals
  int get hashCode => 17;

  @override
  List<Object?> get props => [value, ...baseProps];

  @override
  String defaultLabel(int index) => 'collision $value';
}

class _Payload extends SampledSeries {
  const _Payload(super.source, this.value);
  final int value;
}

class _Sampler implements PlotSampler {
  final requests = <PlotSampleRequest>[];
  bool fail = false;
  Completer<PlotFrame>? pending;
  bool provideFit = false;
  int payload = 0;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    requests.add(request);
    if (fail) throw StateError('sync sample error');
    if (pending case final active?) {
      pending = null;
      return active.future;
    }
    return SynchronousFuture(
      PlotFrame(
        series: [
          for (final source in request.spec.series)
            if (source is FunctionSeries)
              SampledCurveSeries(
                source,
                const SampledCurve(
                  [
                    SampledPoint(x: -1, y: -1, valid: true),
                    SampledPoint(x: 1, y: 1, valid: true),
                  ],
                  [0],
                ),
              )
            else
              _Payload(source, ++payload),
        ],
        revision: request.revision,
        fittedViewport: provideFit && request.config.viewport.isFitted
            ? const ViewportSpec(xMin: -2, xMax: 2, yMin: -3, yMax: 3)
            : null,
      ),
    );
  }
}

// Deliberately value-equal samplers are still independent data sources.
class _EqualSampler extends _Sampler {
  @override
  bool operator ==(Object other) => other is _EqualSampler;

  @override
  int get hashCode => 1;
}

Widget _app(Widget plot) => MaterialApp(
  home: Center(child: SizedBox(width: 400, height: 300, child: plot)),
);

void main() {
  final spec = PlotSpec(series: [FunctionSeries(expression: 'x')]);

  testWidgets('synchronous throw while building Plot publishes diagnostic', (
    tester,
  ) async {
    final sampler = _Sampler()..fail = true;
    final controller = PlotController();
    await tester.pumpWidget(
      _app(Plot(spec: spec, sampler: sampler, controller: controller)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(controller.frame?.status, PlotSampleStatus.error);
    expect(controller.diagnostic?.cause, PlotFrameFailureCause.samplerThrew);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets(
    'synchronous throw while building StaticPlot stays within widget',
    (tester) async {
      final sampler = _Sampler()..fail = true;
      await tester.pumpWidget(_app(StaticPlot(spec: spec, sampler: sampler)));
      await tester.pump();
      expect(tester.takeException(), isNull);
      sampler.fail = false;
      await tester.pumpWidget(
        _app(
          StaticPlot(
            spec: PlotSpec(series: [FunctionSeries(expression: '2*x')]),
            sampler: sampler,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(sampler.requests.length, 2);
    },
  );

  testWidgets(
    'pending synchronous throw is reported, then next request recovers synchronously',
    (tester) async {
      final complete = Completer<PlotFrame>();
      final sampler = _Sampler()..pending = complete;
      final controller = PlotController();
      Widget plot(int k) => _app(
        Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: '$k*x')]),
          sampler: sampler,
          controller: controller,
        ),
      );
      await tester.pumpWidget(plot(1));
      await tester.pumpWidget(plot(2));
      sampler.fail = true;
      complete.complete(
        PlotFrame(series: const [], revision: sampler.requests.first.revision),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(controller.diagnostic?.cause, PlotFrameFailureCause.samplerThrew);
      sampler.fail = false;
      await tester.pumpWidget(plot(3));
      await tester.pump();
      expect(controller.frame?.status, PlotSampleStatus.complete);
      expect(controller.diagnostic, isNull);
      expect(sampler.requests.length, greaterThanOrEqualTo(3));
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );

  testWidgets('StaticPlot resamples when distinct specs have identical hash', (
    tester,
  ) async {
    final sampler = _Sampler();
    final a = PlotSpec(series: [_CollisionSeries(1)]);
    final b = PlotSpec(series: [_CollisionSeries(2)]);
    expect(a, isNot(equals(b)));
    expect(a.hashCode, b.hashCode);
    await tester.pumpWidget(_app(StaticPlot(spec: a, sampler: sampler)));
    await tester.pumpWidget(_app(StaticPlot(spec: b, sampler: sampler)));
    expect(sampler.requests.last.spec, b);
    final count = sampler.requests.length;
    await tester.pumpWidget(_app(StaticPlot(spec: b, sampler: sampler)));
    expect(sampler.requests.length, count);
  });

  testWidgets('StaticPlot dispatches a new equal-but-distinct sampler', (
    tester,
  ) async {
    final first = _EqualSampler();
    final next = _EqualSampler();
    await tester.pumpWidget(_app(StaticPlot(spec: spec, sampler: first)));
    await tester.pumpWidget(_app(StaticPlot(spec: spec, sampler: next)));
    expect(first.requests, hasLength(1));
    expect(next.requests, hasLength(1));
  });

  testWidgets('Plot ignores a previous sampler result on identity swap', (
    tester,
  ) async {
    final complete = Completer<PlotFrame>();
    final first = _EqualSampler()..pending = complete;
    final next = _EqualSampler()..pending = Completer<PlotFrame>();
    final controller = PlotController();
    await tester.pumpWidget(
      _app(Plot(spec: spec, sampler: first, controller: controller)),
    );
    final nextCompletion = next.pending!;
    await tester.pumpWidget(
      _app(Plot(spec: spec, sampler: next, controller: controller)),
    );
    complete.complete(
      PlotFrame(series: const [], revision: first.requests.first.revision),
    );
    await tester.pump();
    expect(next.requests, isNotEmpty);
    expect(controller.frame, isNull);
    final accepted = PlotFrame(
      series: const [],
      revision: next.requests.first.revision,
    );
    nextCompletion.complete(accepted);
    await tester.pump();
    expect(identical(controller.frame, accepted), isTrue);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets(
    'controller publishes each fresh host sample, even with source-only props',
    (tester) async {
      final sampler = _Sampler();
      final controller = PlotController();
      final host = PlotSpec(series: [_CollisionSeries(1)]);
      await tester.pumpWidget(
        _app(Plot(spec: host, sampler: sampler, controller: controller)),
      );
      await tester.pump();
      final old = controller.frame!.series.single as _Payload;
      await tester.pumpWidget(
        _app(
          Plot(
            spec: host,
            sampler: sampler,
            controller: controller,
            parameters: const PlotParameters({'a': 2}),
          ),
        ),
      );
      await tester.pump();
      final latest = controller.frame!.series.single as _Payload;
      expect(
        old,
        equals(latest),
        reason: 'host did not override source-only props',
      );
      expect(latest.value, greaterThan(old.value));
      expect(identical(old, latest), isFalse);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );

  testWidgets(
    'controller export preserves fit and zoom after a parameter edit',
    (tester) async {
      final sampler = _Sampler()..provideFit = true;
      final controller = PlotController();
      Widget plot(PlotParameters parameters) => _app(
        Plot(
          spec: spec,
          sampler: sampler,
          controller: controller,
          viewport: const ViewportSpec(),
          parameters: parameters,
        ),
      );
      await tester.pumpWidget(plot(PlotParameters.empty));
      await tester.pump();
      controller.zoomIn();
      await tester.pumpAndSettle();
      await tester.pumpWidget(plot(const PlotParameters({'a': 2})));
      await tester.pumpAndSettle();
      final bounds = controller.renderedBounds;
      sampler.fail =
          true; // Capture the export request before offscreen image rendering.
      await expectLater(controller.toImage(), throwsStateError);
      final request = sampler.requests.last;
      expect(request.config.viewport.isFitted, isFalse);
      final ctx = PlotRenderContext(
        request.config,
        PanZoom.clamp(request.panZoom, request.config),
        request.size,
      );
      expect(ctx.xRange.min, closeTo(bounds.xMin, 1e-8));
      expect(ctx.xRange.max, closeTo(bounds.xMax, 1e-8));
      expect(ctx.yRange.min, closeTo(bounds.yMin, 1e-8));
      expect(ctx.yRange.max, closeTo(bounds.yMax, 1e-8));
      await expectLater(controller.toPng(), throwsStateError);
      expect(sampler.requests.last.config.viewport.isFitted, isFalse);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );

  test('rejects nonfinite, nonpositive, too-small or overflowed pixel sizes before sampling', () async {
    final sampler = _Sampler()..fail = true;
    final config = ResolvedConfig(theme: PlotTheme.light());
    for (final ratio in [
      0.0,
      -1.0,
      double.nan,
      double.infinity,
      0.001,
      double.maxFinite,
      1e10,
    ]) {
      await expectLater(
        PlotToImage.toUiImage(
          spec: spec,
          config: config,
          sampler: sampler,
          panZoom: const PanZoom(),
          size: const Size(30, 20),
          devicePixelRatio: ratio,
        ),
        throwsArgumentError,
      );
    }
    expect(sampler.requests, isEmpty);
  });

  test('fractional physical dimensions truncate to whole pixels', () async {
    final image = await PlotToImage.toUiImage(
      spec: PlotSpec.empty,
      config: ResolvedConfig(theme: PlotTheme.light()),
      sampler: _Sampler(),
      panZoom: const PanZoom(),
      size: const Size(20.75, 18.25),
      devicePixelRatio: 1.5,
    );
    try {
      expect(image.width, 31);
      expect(image.height, 27);
    } finally {
      image.dispose();
    }
  });
}
