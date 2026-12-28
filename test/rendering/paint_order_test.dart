import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/constants.dart';

const _size = Size(300, 240);
const _viewport = ViewportSpec(
  xMin: -5,
  xMax: 5,
  yMin: -4,
  yMax: 4,
  lockAspectRatio: false,
);
const _axisColor = Color(0xFF00FF00);
final _theme = PlotTheme.light().copyWith(axisColor: _axisColor);

/// The colours of a plot of [series], drawn by the static widget, by the
/// interactive one, and by the export.
Future<List<int Function(double x, double y)>> _paintEverywhere(
  WidgetTester tester,
  List<PlotSeries> series, {
  PlotRenderers renderers = const PlotRenderers.empty(),
}) async {
  final spec = PlotSpec(series: series);
  final key = GlobalKey();
  final shots = <ui.Image>[];
  for (final plot in <Widget>[
    StaticPlot(
      spec: spec,
      viewport: _viewport,
      theme: _theme,
      renderers: renderers,
    ),
    Plot(
      spec: spec,
      viewport: _viewport,
      theme: _theme,
      renderers: renderers,
      overlays: const [],
    ),
  ]) {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.fromSize(
            size: _size,
            child: RepaintBoundary(key: key, child: plot),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    shots.add((await tester.runAsync(boundary.toImage))!);
  }
  shots.add(
    (await tester.runAsync(
      () => PlotToImage.toUiImage(
        spec: spec,
        config: ResolvedConfig(
          viewport: _viewport,
          theme: _theme,
          renderers: renderers,
        ),
        panZoom: const PanZoom(),
        sampler: SyncExpressionSampler(),
        size: _size,
      ),
    ))!,
  );
  return [
    for (final image in shots)
      await () async {
        final bytes = (await tester.runAsync<ByteData?>(image.toByteData))!;
        return (double x, double y) {
          final px = ((x + 5) / 10 * _size.width).round();
          final py = ((4 - y) / 8 * _size.height).round();
          final rgba = bytes.getUint32((py * image.width + px) * 4);
          return rgba >> 8;
        };
      }(),
  ];
}

class _BrokenRenderer extends SeriesRenderer {
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries series,
    Color color,
  ) {
    canvas
      ..save()
      ..translate(1000, 1000);
    throw StateError('broken');
  }
}

void main() {
  const red = Color(0xFFFF0000);
  final dark = PlotConstants.defaultHeatmapColors.first.toARGB32() & 0xFFFFFF;

  testWidgets('a heatmap stays under the axes and the other series', (
    tester,
  ) async {
    for (final at in await _paintEverywhere(tester, [
      FunctionSeries(expression: '2', color: red, lineWidth: 4),
      HeatmapSeries(expression: '0*x', minZ: 0, maxZ: 1),
    ])) {
      expect(at(-3.3, -2.7), dark, reason: 'the heatmap covers the grid');
      expect(at(-3.3, 0), 0x00FF00, reason: 'the axis lies on top');
      expect(at(1.3, 2), 0xFF0000, reason: 'the curve lies on top');
    }
  });

  testWidgets('filled contours stay under the axes', (tester) async {
    for (final at in await _paintEverywhere(tester, [
      ContourSeries(
        expression: 'y',
        levels: const [3.5],
        filled: true,
        fillOpacity: 1,
      ),
    ])) {
      expect(at(-3.3, -2.7), dark);
      expect(at(-3.3, 0), 0x00FF00);
    }
  });

  testWidgets('a series that fails to draw leaves the others alone', (
    tester,
  ) async {
    final reported = <Object>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    final shots = await _paintEverywhere(tester, [
      PointSeries(position: PlotPoint.at(1, 1)),
      FunctionSeries(
        expression: '2',
        style: const SeriesStyle(color: red, lineWidth: 4),
      ),
    ], renderers: PlotRenderers(series: {PointSeries: _BrokenRenderer()}));
    FlutterError.onError = before;
    for (final at in shots) {
      expect(at(1.3, 2), 0xFF0000);
    }
    expect(reported.whereType<StateError>(), isNotEmpty);
    expect(reported.whereType<StateError>(), hasLength(reported.length));
  });

  group('automatic contour levels', () {
    List<double> levels(String expression, {ViewportSpec? viewport}) {
      final config = ResolvedConfig(viewport: viewport ?? _viewport);
      final frame = SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [ContourSeries(expression: expression)]),
          config: config,
          panZoom: const PanZoom(),
          size: _size,
          revision: 1,
        ),
      );
      late List<double> found;
      frame.then((f) {
        found = (f.series.single as SampledContourSeries).levels;
      });
      return found;
    }

    test('are round and cover the values in view', () {
      expect(levels('x'), containsAllInOrder([-4, -2, -1, 0, 1, 2, 4]));
      expect(levels('x'), everyElement(predicate((double z) => z % 1 == 0)));
      expect(levels('x/10'), hasLength(levels('x').length));
      expect(levels('x/10'), containsAllInOrder([-0.4, 0.3]));
      expect(levels('x*1000000'), contains(2e6));
    });

    test('are not taken over by a pole', () {
      expect(levels('1/(x^2+y^2)').last, lessThan(20));
      expect(levels('1/(x^2+y^2)').length, inInclusiveRange(4, 12));
    });

    test('are absent for a flat or undefined field', () {
      expect(levels('3'), isEmpty);
      expect(levels('sqrt(0-1-x^2)'), isEmpty);
    });
  });

  test('a heatmap finds its own range', () async {
    Future<SampledHeatmapSeries> sample(HeatmapSeries series) async =>
        (await SyncExpressionSampler().sample(
              PlotSampleRequest(
                spec: PlotSpec(series: [series]),
                config: ResolvedConfig(viewport: _viewport),
                panZoom: const PanZoom(),
                size: _size,
                revision: 1,
              ),
            )).series.single
            as SampledHeatmapSeries;

    final open = await sample(
      HeatmapSeries(expression: '10*x', resolution: 40),
    );
    expect(open.minZ, closeTo(-48.75, 1e-9));
    expect(open.maxZ, closeTo(48.75, 1e-9));
    final half = await sample(
      HeatmapSeries(expression: '10*x', resolution: 40, minZ: 0),
    );
    expect(half.minZ, 0);
    expect(half.maxZ, closeTo(48.75, 1e-9));
    final flat = await sample(HeatmapSeries(expression: '3'));
    expect(flat.minZ, 3);
    expect(flat.maxZ, 3);
    final above = await sample(HeatmapSeries(expression: 'x', minZ: 100));
    expect(above.maxZ, greaterThanOrEqualTo(above.minZ));
  });
}
