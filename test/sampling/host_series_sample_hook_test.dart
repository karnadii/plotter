// A host-defined series takes part in auto-fit, point-of-interest cycling and
// tapping through `SeriesRenderer.sample`, with the default sampler.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/interaction_handler.dart';

final class _Host extends PlotSeries {
  _Host({this.x0 = 100, this.x1 = 200, this.y0 = 5, this.y1 = 9, super.visible})
    : super(label: 'host');

  final double x0, x1, y0, y1;

  @override
  List<Object?> get props => [x0, x1, y0, y1, ...baseProps];

  @override
  String defaultLabel(int index) => 'host';
}

final class _HostSample extends SampledSeries {
  const _HostSample(super.source, this.xExtent, this.yExtent, this.pois);

  @override
  final ViewportRange? xExtent;
  @override
  final ViewportRange? yExtent;
  final List<SampledPoint> pois;
  @override
  List<SampledPoint> get pointsOfInterest => pois;
}

/// Reports extents and one POI, and records what the context told it.
final class _HostRenderer extends SeriesRenderer {
  _HostRenderer({this.withSample = true, this.throws = false});

  final bool withSample;
  final bool throws;
  final contexts = <SeriesSampleContext>[];

  @override
  SampledSeries? sample(PlotSeries series, SeriesSampleContext context) {
    if (throws) throw StateError('boom');
    contexts.add(context);
    if (!withSample) return null;
    final s = series as _Host;
    return _HostSample(
      s,
      ViewportRange(s.x0, s.x1),
      ViewportRange(s.y0, s.y1),
      [
        SampledPoint(
          x: (s.x0 + s.x1) / 2,
          y: (s.y0 + s.y1) / 2,
          valid: true,
          poiKind: PoiKind.root,
        ),
      ],
    );
  }

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {}
}

const _fit = ViewportSpec();

Future<PlotFrame> _sample(
  List<PlotSeries> series,
  SeriesRenderer renderer, {
  PlotParameters parameters = PlotParameters.empty,
  PlotSamplingPhase phase = PlotSamplingPhase.settled,
}) => SyncExpressionSampler().sample(
  PlotSampleRequest(
    spec: PlotSpec(series: series),
    config: ResolvedConfig(
      viewport: _fit,
      renderers: PlotRenderers(series: {_Host: renderer}),
    ),
    panZoom: const PanZoom(),
    size: const ui.Size(400, 300),
    parameters: parameters,
    phase: phase,
    revision: 1,
  ),
);

void main() {
  group('auto-fit', () {
    test('a host series with extents shapes the fit', () async {
      final frame = await _sample([_Host()], _HostRenderer());
      final fit = frame.fittedViewport!;
      expect(fit.xMin, lessThanOrEqualTo(100));
      expect(fit.xMax, greaterThanOrEqualTo(200));
      expect(fit.yMin, lessThanOrEqualTo(5));
      expect(fit.yMax, greaterThanOrEqualTo(9));
    });

    test(
      'without a sample hook it is a plain wrapper and gets the usual view',
      () async {
        final frame = await _sample([
          _Host(),
        ], _HostRenderer(withSample: false));
        expect(frame.fittedViewport?.xMax, 10);
        expect(frame.series.single, isA<SampledRawSeries>());
      },
    );

    test('is widened together with the built-in series', () async {
      final frame = await _sample([
        FunctionSeries(expression: 'x'),
        _Host(),
      ], _HostRenderer());
      final fit = frame.fittedViewport!;
      expect(fit.xMax, greaterThanOrEqualTo(200), reason: 'reaches the host');
      expect(fit.xMin, lessThanOrEqualTo(-1), reason: 'and keeps the curve');
    });

    test('a hidden host series is ignored', () async {
      final frame = await _sample([_Host(visible: false)], _HostRenderer());
      expect(frame.fittedViewport, isNull);
    });
  });

  group('the sample context', () {
    test('evaluates expressions with the frame\'s parameters', () async {
      final renderer = _HostRenderer();
      await _sample(
        [_Host()],
        renderer,
        parameters: const PlotParameters({'a': 3}),
      );
      expect(renderer.contexts, isNotEmpty);
      expect(renderer.contexts.last.evaluate('a*2', 0), 6);
      expect(renderer.contexts.last.evaluate('x^2', 4), 16);
      expect(renderer.contexts.last.parameters['a'], 3);
    });

    test('says whether the plot is moving', () async {
      final settled = _HostRenderer();
      await _sample([_Host()], settled);
      expect(settled.contexts.last.interactive, isFalse);

      final moving = _HostRenderer();
      await _sample([_Host()], moving, phase: PlotSamplingPhase.interactive);
      expect(moving.contexts.last.interactive, isTrue);
    });
  });

  group('failure', () {
    test('a throwing sample is reported and the series still draws', () async {
      final frame = await _sample([_Host()], _HostRenderer(throws: true));
      expect(frame.diagnostic?.cause, PlotFrameFailureCause.engineFault);
      expect(frame.diagnostic?.message, contains('_Host'));
      expect(frame.series.single, isA<SampledRawSeries>());
    });
  });

  group('points of interest', () {
    Future<PlotController> mount(WidgetTester tester) async {
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: Plot(
              spec: PlotSpec(series: [_Host(x0: -2, x1: 2, y0: -1, y1: 1)]),
              interaction: const PlotInteraction(enableKeyboard: true),
              viewport: const ViewportSpec(
                xMin: -3,
                xMax: 3,
                yMin: -2,
                yMax: 2,
              ),
              renderers: PlotRenderers(series: {_Host: _HostRenderer()}),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('the keyboard reaches a host series\' POI', (tester) async {
      final controller = await mount(tester);
      final handler = controller.plotState!.interactionHandler;
      handler.onKeyEvent(
        KeyDownEvent(
          logicalKey: LogicalKeyboardKey.bracketRight,
          physicalKey: PhysicalKeyboardKey.keyA,
          timeStamp: Duration.zero,
        ),
        const ui.Size(400, 300),
      );
      await tester.pump();
      final hit = controller.activePoi;
      expect(hit, isNotNull, reason: '`]` must reach a host-defined POI');
      expect(hit!.series, isA<_Host>());
      expect(hit.point.poiKind, PoiKind.root);
    });
  });
}
