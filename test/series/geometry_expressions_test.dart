// Geometry series take PlotPoint / expression fields, so a figure follows the
// plot's parameters. Covers PlotPoint itself, the sampler, undefined figures,
// construction-time validation, auto-fit and a dragged-point round trip.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

const _size = ui.Size(200, 200);
const _bounds = ViewportSpec(
  xMin: -5,
  xMax: 5,
  yMin: -5,
  yMax: 5,
  lockAspectRatio: false,
);

Future<PlotFrame> _frame(
  List<PlotSeries> series, {
  PlotParameters params = PlotParameters.empty,
  ViewportSpec viewport = _bounds,
}) => SyncExpressionSampler().sample(
  PlotSampleRequest(
    spec: PlotSpec(series: series),
    config: ResolvedConfig(viewport: viewport),
    panZoom: const PanZoom(),
    size: _size,
    parameters: params,
    revision: 1,
  ),
);

/// Pixels the painter puts down for [series] with [params].
Future<int> _ink(
  List<PlotSeries> series, {
  PlotParameters params = PlotParameters.empty,
}) async {
  final config = ResolvedConfig(viewport: _bounds);
  final frame = await _frame(series, params: params);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(Offset.zero & _size, Paint()..color = Colors.white);
  StaticPlotPainter(
    frame: frame,
    config: config,
    panZoom: const PanZoom(),
  ).paint(canvas, _size);
  final image = await recorder.endRecording().toImage(200, 200);
  addTearDown(image.dispose);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  var count = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    if (bytes[i] < 200 || bytes[i + 1] < 200 || bytes[i + 2] < 200) count++;
  }
  return count;
}

T _only<T extends SampledSeries>(PlotFrame frame) => frame.series.single as T;

void main() {
  group('PlotPoint', () {
    test('a fixed point and the same expressions are equal', () {
      expect(const PlotPoint.at(1, 2), const PlotPoint('1', '2'));
      expect(
        const PlotPoint.at(1, 2).hashCode,
        const PlotPoint('1', '2').hashCode,
      );
      expect(const PlotPoint('a', 'b'), isNot(const PlotPoint('a', 'c')));
      expect(
        PlotPoint.fromOffset(const Offset(3, 4)),
        const PlotPoint.at(3, 4),
      );
      expect(PlotPoint.zero, const PlotPoint.at(0, 0));
    });

    test('knows which coordinates are plain numbers', () {
      expect(const PlotPoint.at(1.5, -2).literalOffset, const Offset(1.5, -2));
      expect(
        const PlotPoint('1e3', ' 2 ').literalOffset,
        const Offset(1000, 2),
      );
      expect(const PlotPoint('a', '2').literalOffset, isNull);
      expect(const PlotPoint('a', '2').yLiteral, 2);
      expect(const PlotPoint('a', '2').xLiteral, isNull);
      expect(const PlotPoint.at(1, 2).x, '1.0');
    });

    test('resolve evaluates only what is not a number', () {
      final seen = <String>[];
      final resolved = const PlotPoint('a + 1', '2').resolve((e) {
        seen.add(e);
        return 10;
      });
      expect(resolved, const Offset(10, 2));
      expect(seen, ['a + 1'], reason: 'the literal 2 is never evaluated');
      expect(PlotPoint.resolveScalar('0.5', (_) => 99), 0.5);
      expect(PlotPoint.resolveScalar('r', (_) => 7), 7);
    });
  });

  group('the sampler follows the parameters', () {
    const p1 = PlotParameters({'a': 1, 'b': 2, 'r': 3});
    const p2 = PlotParameters({'a': 4, 'b': -1, 'r': 0.5});

    test('segment', () async {
      final s = SegmentSeries(
        start: PlotPoint('a', 'b'),
        end: const PlotPoint.at(3, 1),
      );
      final f1 = _only<SampledSegmentSeries>(await _frame([s], params: p1));
      final f2 = _only<SampledSegmentSeries>(await _frame([s], params: p2));
      expect((f1.start, f1.end), (const Offset(1, 2), const Offset(3, 1)));
      expect(f2.start, const Offset(4, -1));
    });

    test('line and ray', () async {
      final line = LineSeries(
        point1: PlotPoint('a', 'b'),
        point2: const PlotPoint.at(0, 0),
      );
      final ray = RaySeries(
        origin: const PlotPoint.at(0, 0),
        through: PlotPoint('a', 'b'),
      );
      final l = _only<SampledLineSeries>(await _frame([line], params: p2));
      final r = _only<SampledRaySeries>(await _frame([ray], params: p2));
      expect(l.point1, const Offset(4, -1));
      expect(r.direction, const Offset(4, -1));
    });

    test('circle and arc', () async {
      final c = CircleSeries(center: PlotPoint('a', 'b'), radius: 'r');
      final arc = ArcSeries(
        center: const PlotPoint.at(0, 0),
        radius: 'r',
        startAngle: '0',
        endAngle: 'pi/2',
      );
      final cs = _only<SampledCircleSeries>(await _frame([c], params: p1));
      expect((cs.center, cs.radius), (const Offset(1, 2), 3));
      final as = _only<SampledArcSeries>(await _frame([arc], params: p2));
      expect(as.radius, 0.5);
      expect(as.endAngle, closeTo(1.5707963, 1e-6));
    });

    test('polygon and angle', () async {
      final poly = PolygonSeries(
        vertices: [
          const PlotPoint.at(0, 0),
          PlotPoint('a', 0.toString()),
          PlotPoint('a', 'b'),
        ],
      );
      final angle = AngleSeries(
        point1: PlotPoint('a', '0'),
        vertex: const PlotPoint.at(0, 0),
        point2: PlotPoint('0', 'b'),
        radius: 'r',
      );
      final ps = _only<SampledPolygonSeries>(await _frame([poly], params: p1));
      expect(ps.vertices, [
        Offset.zero,
        const Offset(1, 0),
        const Offset(1, 2),
      ]);
      final an = _only<SampledAngleSeries>(await _frame([angle], params: p1));
      expect(
        (an.point1, an.point2, an.radius),
        (const Offset(1, 0), const Offset(0, 2), 3),
      );
    });
  });

  group('undefined figures', () {
    // Each draws nothing, stays in the frame, and a defined control draws.
    final cases = <String, (PlotSeries, PlotSeries, PlotParameters)>{
      'circle with a negative radius': (
        CircleSeries(center: PlotPoint.zero, radius: 'r'),
        CircleSeries(center: PlotPoint.zero, radius: '2'),
        const PlotParameters({'r': -1}),
      ),
      'circle with an unknown name': (
        CircleSeries(center: PlotPoint.zero, radius: 'nope'),
        CircleSeries(center: PlotPoint.zero, radius: '2'),
        PlotParameters.empty,
      ),
      'segment with a non-finite endpoint': (
        SegmentSeries(start: PlotPoint.zero, end: PlotPoint('1/0', '1')),
        SegmentSeries(start: PlotPoint.zero, end: const PlotPoint.at(2, 2)),
        PlotParameters.empty,
      ),
      'line through one point': (
        LineSeries(point1: PlotPoint('a', 'a'), point2: PlotPoint('a', 'a')),
        LineSeries(point1: PlotPoint.zero, point2: const PlotPoint.at(1, 1)),
        const PlotParameters({'a': 1}),
      ),
      'ray with coincident points': (
        RaySeries(origin: PlotPoint.zero, through: PlotPoint('a', 'a')),
        RaySeries(origin: PlotPoint.zero, through: const PlotPoint.at(1, 1)),
        const PlotParameters({'a': 0}),
      ),
      'arc with a missing angle': (
        ArcSeries(
          center: PlotPoint.zero,
          radius: '2',
          startAngle: '0',
          endAngle: 'q',
        ),
        ArcSeries(
          center: PlotPoint.zero,
          radius: '2',
          startAngle: '0',
          endAngle: '2',
        ),
        PlotParameters.empty,
      ),
      'polygon with one bad vertex': (
        PolygonSeries(
          vertices: [
            PlotPoint.zero,
            const PlotPoint.at(2, 0),
            PlotPoint('z', '2'),
          ],
        ),
        PolygonSeries(
          vertices: const [
            PlotPoint.at(0, 0),
            PlotPoint.at(2, 0),
            PlotPoint.at(2, 2),
          ],
        ),
        PlotParameters.empty,
      ),
      'angle with an arm on the vertex': (
        AngleSeries(
          point1: PlotPoint('a', '0'),
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 2),
        ),
        AngleSeries(
          point1: const PlotPoint.at(2, 0),
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 2),
        ),
        const PlotParameters({'a': 0}),
      ),
    };

    cases.forEach((name, c) {
      final (undefinedSeries, control, params) = c;
      test(name, () async {
        final frame = await _frame([undefinedSeries], params: params);
        expect(
          frame.series,
          hasLength(1),
          reason: 'kept, so palette slots hold',
        );
        expect(frame.series.single.isDefined, isFalse);
        expect(await _ink([undefinedSeries], params: params), 0);
        expect(
          await _ink([control], params: params),
          greaterThan(0),
          reason: 'the control draws, so zero ink is meaningful',
        );
      });
    });

    test('an undefined series does not shift the others\' colours', () async {
      // The slot is kept: the series after it is still entry 1 of 2.
      final frame = await _frame([
        CircleSeries(center: PlotPoint.zero, radius: 'nope'),
        CircleSeries(center: PlotPoint.zero, radius: '2'),
      ]);
      expect(frame.series, hasLength(2));
      expect(frame.series[0].isDefined, isFalse);
      expect(frame.series[1].isDefined, isTrue);
    });

    cases.forEach((name, c) {
      final (undefinedSeries, _, params) = c;
      test('$name cannot be snapped to', () async {
        final config = ResolvedConfig(viewport: _bounds);
        final frame = await _frame([undefinedSeries], params: params);
        // Probe a spread of canvas positions, including the centre where most
        // of these figures would sit if they were defined.
        for (final dx in [20.0, 60.0, 100.0, 140.0, 180.0]) {
          for (final dy in [20.0, 100.0, 180.0]) {
            expect(
              PlotPainterUtils.findSnapResult(
                Offset(dx, dy),
                _size,
                frame,
                config,
                const PanZoom(),
                forceSnap: true,
              ),
              isNull,
              reason: '$name at ($dx, $dy)',
            );
          }
        }
      });
    });
  });

  group('construction', () {
    test('rejects a bad fixed value but not an expression', () {
      expect(
        () => CircleSeries(center: PlotPoint.zero, radius: '-1'),
        throwsArgumentError,
      );
      expect(
        () => CircleSeries(center: PlotPoint.zero, radius: '0'),
        throwsArgumentError,
      );
      expect(
        () => CircleSeries(center: PlotPoint.zero, radius: ''),
        throwsArgumentError,
      );
      expect(
        () => CircleSeries(center: PlotPoint.zero, radius: 'Infinity'),
        throwsArgumentError,
      );
      expect(
        () => SegmentSeries(
          start: const PlotPoint.at(double.nan, 0),
          end: PlotPoint.zero,
        ),
        throwsArgumentError,
      );
      expect(
        () => LineSeries(
          point1: const PlotPoint.at(1, 1),
          point2: const PlotPoint('1', '1'),
        ),
        throwsArgumentError,
      );
      expect(
        () => RaySeries(origin: PlotPoint.zero, through: PlotPoint.zero),
        throwsArgumentError,
      );
      expect(
        () => AngleSeries(
          point1: PlotPoint.zero,
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 1),
        ),
        throwsArgumentError,
      );
      // Not knowable until sampled: accepted.
      expect(
        () => CircleSeries(center: PlotPoint('a', 'b'), radius: 'r'),
        returnsNormally,
      );
      expect(
        () => LineSeries(
          point1: PlotPoint('a', '0'),
          point2: PlotPoint('a', '0'),
        ),
        returnsNormally,
      );
    });
  });

  group('auto-fit', () {
    test('follows an expression-driven circle', () async {
      const fit = ViewportSpec();
      final frame = await _frame(
        [CircleSeries(center: PlotPoint('a', 'b'), radius: 'r')],
        params: const PlotParameters({'a': 100, 'b': 50, 'r': 10}),
        viewport: fit,
      );
      final v = frame.fittedViewport!;
      expect(v.xMin, lessThanOrEqualTo(90));
      expect(v.xMax, greaterThanOrEqualTo(110));
      expect(v.yMin, lessThanOrEqualTo(40));
      expect(v.yMax, greaterThanOrEqualTo(60));
    });

    test('an undefined figure does not break or shape the fit', () async {
      const fit = ViewportSpec();
      final frame = await _frame(
        [
          CircleSeries(center: PlotPoint('a', 'b'), radius: 'nope'),
          SegmentSeries(start: PlotPoint.zero, end: const PlotPoint.at(2, 3)),
        ],
        params: const PlotParameters({'a': 1000, 'b': 1000}),
        viewport: fit,
      );
      final v = frame.fittedViewport!;
      expect(
        v.xMax,
        lessThan(100),
        reason: 'the 1000,1000 circle is undefined',
      );
    });
  });

  testWidgets('dragged points drive a segment, fed back through parameters', (
    tester,
  ) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    var params = const PlotParameters({'a': 0.0, 'b': 0.0});
    late StateSetter set;
    controller.signals.parameters.addListener(
      () => set(() => params = controller.parameters),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 800,
            height: 600,
            child: StatefulBuilder(
              builder: (context, setState) {
                set = setState;
                return Plot(
                  spec: PlotSpec(
                    series: [
                      SegmentSeries(
                        start: PlotPoint.zero,
                        end: PlotPoint('a', 'b'),
                      ),
                    ],
                  ),
                  viewport: const ViewportSpec(
                    xMin: -10,
                    xMax: 10,
                    yMin: -10,
                    yMax: 10,
                    lockAspectRatio: false,
                  ),
                  parameters: params,
                  draggablePoints: const [
                    DraggablePoint(xParam: 'a', yParam: 'b', radius: 10),
                  ],
                  controller: controller,
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.dragFrom(const Offset(400, 300), const Offset(40, -30));
    await tester.pumpAndSettle();

    final end = _only<SampledSegmentSeries>(controller.plotState!.frame!).end;
    expect(end.dx, closeTo(params['a']!, 1e-9));
    expect(end.dy, closeTo(params['b']!, 1e-9));
    expect(end.dx, isNot(0), reason: 'the drag moved the segment end');
  });
}
