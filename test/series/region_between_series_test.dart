import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/series_renderers/region_between_series_renderer.dart';
import 'package:plotter/src/core/constants.dart';

import '../support/fit.dart';

/// End-to-end coverage for the first-class
/// [RegionBetweenSeries]: construction validation, Equatable/copyWith,
/// parameterized sampling of two expressions, filled-band rendering (pixel
/// probes), log-axis guards, empty data, and upper-polyline snapping.
const _fill = Color(0xFF0000FF);

ResolvedConfig _config({ScaleSpec? scale}) => ResolvedConfig(
  viewport: const vp.ViewportSpec(
    xMin: -1,
    xMax: 4,
    yMin: -4,
    yMax: 4,
    lockAspectRatio: false,
  ),
  scale: scale ?? const ScaleSpec(),
);

PlotRenderContext _ctx(ResolvedConfig config) =>
    PlotRenderContext(config, const PanZoom(), const Size(400, 400));

Future<Uint8List> _pixels(
  SampledRegionBetweenSeries sampled,
  ResolvedConfig config,
) async {
  const size = Size(400, 400);
  final ctx = _ctx(config);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
  RegionBetweenSeriesRenderer().render(canvas, ctx, sampled, _fill);
  final image = await recorder.endRecording().toImage(400, 400);
  addTearDown(image.dispose);
  return (await image.toByteData(format: ImageByteFormat.rawRgba))!.buffer
      .asUint8List();
}

/// Number of pixels whose red channel dropped below the white background —
/// a cheap ink detector for blue fill/strokes.
int _ink(Uint8List bytes) {
  var count = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    if (bytes[i] < 250) count++;
  }
  return count;
}

bool _hasInk(
  Uint8List bytes,
  double mathX,
  double mathY,
  ResolvedConfig config,
) {
  final ctx = _ctx(config);
  final cx = ctx.mapX(mathX).round();
  final cy = ctx.mapYForAxis(mathY, YAxisSide.left).round();
  for (var dy = -2; dy <= 2; dy++) {
    for (var dx = -2; dx <= 2; dx++) {
      final x = cx + dx;
      final y = cy + dy;
      if (x < 0 || y < 0 || x >= 400 || y >= 400) continue;
      if (bytes[(y * 400 + x) * 4] < 250) return true;
    }
  }
  return false;
}

List<RegionBetweenSample> _band(
  double upper,
  double lower, {
  double xMin = -1,
  double xMax = 4,
  double step = 0.25,
}) {
  final samples = <RegionBetweenSample>[];
  for (var x = xMin; x <= xMax + 1e-9; x += step) {
    samples.add(RegionBetweenSample(x, upper, lower));
  }
  return samples;
}

Future<SampledRegionBetweenSeries> _sample(
  RegionBetweenSeries series, {
  Size size = const Size(200, 200),
  PlotParameters parameters = PlotParameters.empty,
}) async {
  final frame = await SyncExpressionSampler().sample(
    PlotSampleRequest(
      spec: PlotSpec(series: [series]),
      config: _config(),
      panZoom: const PanZoom(),
      size: size,
      revision: 1,
      parameters: parameters,
    ),
  );
  return frame.series.single as SampledRegionBetweenSeries;
}

void main() {
  group('RegionBetweenSeries model', () {
    test('construction validates expressions in every build mode', () {
      expect(
        () => RegionBetweenSeries(upperExpression: '', lowerExpression: 'x'),
        throwsArgumentError,
      );
      expect(
        () => RegionBetweenSeries(upperExpression: '   ', lowerExpression: 'x'),
        throwsArgumentError,
      );
      expect(
        () => RegionBetweenSeries(upperExpression: 'x', lowerExpression: '\n'),
        throwsArgumentError,
      );
      expect(
        () =>
            RegionBetweenSeries(upperExpression: 'x + 1', lowerExpression: 'x'),
        returnsNormally,
      );
    });

    test('Equatable props and copyWith round-trip', () {
      final series = RegionBetweenSeries(
        upperExpression: 'x + 1',
        lowerExpression: 'x - 1',
        xMin: '0',
        xMax: '2',
        label: 'A',
      );
      expect(series.props.length, 11); // 4 own fields + 7 baseProps
      expect(series.copyWith(), series);

      final changed = series.copyWith(
        upperExpression: 'x + 2',
        clearXMin: true,
        clearLabel: true,
      );
      expect(changed.upperExpression, 'x + 2');
      expect(changed.lowerExpression, 'x - 1');
      expect(changed.xMin, isNull);
      expect(changed.xMax, '2');
      expect(changed.label, isNull);
      expect(series.xMin, '0');
      expect(series.label, 'A');
      expect(changed, isNot(series));
      expect(changed.props.length, 11);
      expect(() => changed.copyWith(upperExpression: ''), throwsArgumentError);
    });
  });

  group('RegionBetweenSeries sampling', () {
    test(
      'samples two parameterized expressions over a clipped domain',
      () async {
        final sampled = await _sample(
          RegionBetweenSeries(
            upperExpression: 'a * x + 2',
            lowerExpression: 'x',
            xMin: '0',
            xMax: '2',
          ),
          parameters: const PlotParameters({'a': 2.0}),
        );
        expect(sampled.samples, isNotEmpty);
        expect(
          sampled.samples.length,
          lessThanOrEqualTo(PlotConstants.maxSamplingPoints + 1),
        );
        // x-sorted dense walk over the clipped [0, 2] domain.
        for (var i = 1; i < sampled.samples.length; i++) {
          expect(
            sampled.samples[i].x,
            greaterThanOrEqualTo(sampled.samples[i - 1].x),
          );
        }
        final first = sampled.samples.first;
        final last = sampled.samples.last;
        expect(first.x, closeTo(0, 1e-6));
        expect(last.x, closeTo(2, 1e-6));
        expect(first.upper, closeTo(2, 1e-6)); // 2*0 + 2
        expect(first.lower, closeTo(0, 1e-6));
        expect(last.upper, closeTo(6, 1e-6)); // 2*2 + 2
        expect(last.lower, closeTo(2, 1e-6));
      },
    );

    test('parameter changes flow into both bounds', () async {
      final a2 = await _sample(
        RegionBetweenSeries(upperExpression: 'a * x', lowerExpression: '-a'),
        parameters: const PlotParameters({'a': 2.0}),
      );
      final a3 = await _sample(
        RegionBetweenSeries(upperExpression: 'a * x', lowerExpression: '-a'),
        parameters: const PlotParameters({'a': 3.0}),
      );
      final mid2 = a2.samples[a2.samples.length ~/ 2];
      final mid3 = a3.samples[a3.samples.length ~/ 2];
      expect(mid3.upper / mid2.upper, closeTo(1.5, 1e-6));
      expect(mid3.lower / mid2.lower, closeTo(1.5, 1e-6));
    });

    test('honors domainPredicate and drops non-finite bounds', () async {
      final predicate = await _sample(
        RegionBetweenSeries(
          upperExpression: '5',
          lowerExpression: 'x',
          domainPredicate: 'x >= 1',
        ),
      );
      expect(predicate.samples, isNotEmpty);
      for (final s in predicate.samples) {
        expect(s.x, greaterThanOrEqualTo(1.0 - 1e-9));
      }

      // sqrt(x - 2) is undefined for x < 2, so those rows are skipped.
      final finite = await _sample(
        RegionBetweenSeries(
          upperExpression: '5',
          lowerExpression: 'sqrt(x - 2)',
          xMin: '0',
          xMax: '4',
        ),
      );
      expect(finite.samples, isNotEmpty);
      for (final s in finite.samples) {
        expect(s.x, greaterThanOrEqualTo(2.0 - 1e-6));
        expect(s.lower.isFinite, isTrue);
      }
    });

    test('resolves xMin/xMax expressions with parameters', () async {
      final sampled = await _sample(
        RegionBetweenSeries(
          upperExpression: 'x',
          lowerExpression: '0',
          xMin: 'a',
          xMax: 'a + 2',
        ),
        parameters: const PlotParameters({'a': 1.0}),
      );
      expect(sampled.samples.first.x, closeTo(1, 1e-6));
      expect(sampled.samples.last.x, closeTo(3, 1e-6));
    });

    test(
      'caps sample count and yields empty output for a degenerate range',
      () async {
        final capped = await _sample(
          RegionBetweenSeries(upperExpression: 'x', lowerExpression: '-x'),
          size: const Size(100000, 200),
        );
        expect(
          capped.samples.length,
          lessThanOrEqualTo(PlotConstants.maxSamplingPoints + 1),
        );

        final degenerate = await _sample(
          RegionBetweenSeries(
            upperExpression: 'x',
            lowerExpression: '-x',
            xMin: '3',
            xMax: '1',
          ),
        );
        expect(degenerate.samples, isEmpty);
      },
    );
  });

  group('RegionBetweenSeries rendering', () {
    test('renderer registry resolves the new subtype', () {
      final series = RegionBetweenSeries(
        upperExpression: 'x + 1',
        lowerExpression: 'x - 1',
      );
      expect(
        PlotPainterUtils.rendererFor(series),
        isA<RegionBetweenSeriesRenderer>(),
      );
    });

    test('draws a filled horizontal band', () async {
      final config = _config();
      final series = RegionBetweenSeries(
        upperExpression: '3',
        lowerExpression: '1',
        style: const SeriesStyle(fillOpacity: 1.0),
      );
      final bytes = await _pixels(
        SampledRegionBetweenSeries(series, _band(3, 1)),
        config,
      );
      expect(_ink(bytes), greaterThan(0));
      expect(_hasInk(bytes, 1, 2, config), isTrue); // inside the band
      expect(_hasInk(bytes, 1, 3.6, config), isFalse); // above upper
      expect(_hasInk(bytes, 1, 0.4, config), isFalse); // below lower
    });

    test('dashPattern dashes both boundary outlines', () async {
      final config = _config();
      final plain = RegionBetweenSeries(
        upperExpression: '3',
        lowerExpression: '1',
        style: const SeriesStyle(fillOpacity: 0.0),
      );
      final dashed = plain.copyWith(dashPattern: const [6, 6]);
      final noInk = await _pixels(
        SampledRegionBetweenSeries(plain, _band(3, 1)),
        config,
      );
      final withInk = await _pixels(
        SampledRegionBetweenSeries(dashed, _band(3, 1)),
        config,
      );
      expect(_ink(noInk), 0);
      expect(_ink(withInk), greaterThan(0));
      expect(_hasInk(withInk, 1, 3, config), isTrue); // upper boundary
      expect(_hasInk(withInk, 1, 1, config), isTrue); // lower boundary
    });

    test('log-axis guards skip unrepresentable rows', () async {
      final config = _config(
        scale: const ScaleSpec(yScale: ScaleType.logarithmic),
      );
      final series = RegionBetweenSeries(
        upperExpression: '3',
        lowerExpression: '-1',
        style: const SeriesStyle(fillOpacity: 1.0),
      );
      final bytes = await _pixels(
        SampledRegionBetweenSeries(series, _band(3, -1)),
        config,
      );
      expect(_ink(bytes), 0);

      final bothNegative = RegionBetweenSeries(
        upperExpression: '-1',
        lowerExpression: '-3',
        style: const SeriesStyle(fillOpacity: 1.0),
      );
      final other = await _pixels(
        SampledRegionBetweenSeries(bothNegative, _band(-1, -3)),
        config,
      );
      expect(_ink(other), 0);
    });

    test('empty data draws nothing and has no snap target', () async {
      final config = _config();
      final series = RegionBetweenSeries(
        upperExpression: 'x',
        lowerExpression: '-x',
        style: const SeriesStyle(fillOpacity: 1.0),
      );
      final sampled = SampledRegionBetweenSeries(series, const []);
      final bytes = await _pixels(sampled, config);
      expect(_ink(bytes), 0);
      final snap = RegionBetweenSeriesRenderer().snapTo(
        const Offset(200, 200),
        _ctx(config),
        sampled,
      );
      expect(snap, isNull);
    });
  });

  group('RegionBetweenSeries snapTo', () {
    test('returns the nearest point on the upper polyline', () {
      final config = _config();
      final series = RegionBetweenSeries(
        upperExpression: 'x + 1',
        lowerExpression: 'x - 1',
      );
      final samples = _band(3, 1, step: 1);
      final ctx = _ctx(config);
      final target = Offset(
        ctx.mapX(2).round().toDouble(),
        ctx.mapYForAxis(3, YAxisSide.left).round().toDouble(),
      );
      final snap = RegionBetweenSeriesRenderer().snapTo(
        target,
        ctx,
        SampledRegionBetweenSeries(series, samples),
      );
      expect(snap, isNotNull);
      expect(snap!.x, 2);
      expect(snap.y, 3);
      expect(snap.pixelDistance, lessThan(2));
      expect(snap.series, same(series));
    });

    test('guard rejects log-unrepresentable rows', () {
      final config = _config(
        scale: const ScaleSpec(yScale: ScaleType.logarithmic),
      );
      final series = RegionBetweenSeries(
        upperExpression: '3',
        lowerExpression: '-1',
      );
      final snap = RegionBetweenSeriesRenderer().snapTo(
        const Offset(200, 200),
        _ctx(config),
        SampledRegionBetweenSeries(series, _band(3, -1)),
      );
      expect(snap, isNull);
    });
  });

  group('RegionBetweenSeries auto-fit', () {
    test('both bounds contribute to fitted Y bounds', () {
      final current = _config().viewport;
      final series = RegionBetweenSeries(
        upperExpression: '5',
        lowerExpression: '1',
      );

      final fitted = fitSeries([series], window: current);
      expect(fitted, isNotNull);
      expect(fitted!.yMin, lessThanOrEqualTo(1));
      expect(fitted.yMax, greaterThanOrEqualTo(5));

      final frame = PlotFrame(
        series: [SampledRegionBetweenSeries(series, _band(5, 1))],
        revision: 1,
      );
      final fromFrame = fitSampled(frame, window: current);
      expect(fromFrame, isNotNull);
      expect(fromFrame!.yMin, lessThanOrEqualTo(1));
      expect(fromFrame.yMax, greaterThanOrEqualTo(5));
    });
  });
}
