import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Frame times of a whole [Plot] for every type of series, and for heavy ones.
///
/// Each scene is panned, zoomed, animated through a parameter `a`, and hovered.
/// `rest` is the exact frame that follows once nothing moves any more.
/// The numbers are medians in milliseconds of a debug build on a computer, so
/// they only say what a change makes faster or slower. `raster` is what the
/// engine needs for the picture, on the processor instead of a graphics card.
///
/// `flutter test benchmark/series_benchmark_test.dart --name 'heatmap'` runs
/// one scene.
void main() {
  const size = Size(800, 600);

  final random = math.Random(1);
  List<Offset> wave(int count) => [
    for (var i = 0; i < count; i++)
      Offset(
        -10 + 20 * i / count,
        3 * math.sin(i / count * 30) + random.nextDouble(),
      ),
  ];
  List<Offset> cloud(int count) => [
    for (var i = 0; i < count; i++)
      Offset(random.nextDouble() * 20 - 10, random.nextDouble() * 20 - 10),
  ];
  PlotPoint around(double x, double y) => PlotPoint('$x + a', '$y');

  final scenes = <String, List<PlotSeries> Function()>{
    'empty': () => [],
    'function': () => [FunctionSeries(expression: 'sin(a*x)')],
    'function, poles': () => [FunctionSeries(expression: 'tan(a*x)')],
    '10 functions': () => [
      for (var i = 1; i <= 10; i++)
        FunctionSeries(expression: 'sin($i*x + a) + $i/3'),
    ],
    'function, domain': () => [
      FunctionSeries(
        expression: 'sin(a*x)',
        domainPredicate: 'x > -5 and x < 5',
      ),
    ],
    'function, crossings': () => [
      for (final text in ['sin(a*x)', 'cos(2*x)', 'x/4'])
        FunctionSeries(
          expression: text,
          style: const SeriesStyle(showIntersections: true),
        ),
    ],
    'parametric': () => [
      ParametricSeries(
        xExpression: '4*cos(3*t + a)',
        yExpression: '4*sin(2*t)',
        tMax: '2*pi',
      ),
    ],
    'polar': () => [PolarSeries(rExpression: '4*sin(5*theta + a)')],
    'line, 1k points': () => [
      DataSeries(data: wave(1000), showPoints: false, showLines: true),
    ],
    'line, 100k points': () => [
      DataSeries(data: wave(100000), showPoints: false, showLines: true),
    ],
    'line, dashed 10k': () => [
      DataSeries(
        data: wave(10000),
        showPoints: false,
        showLines: true,
        dashPattern: const [6, 4],
      ),
    ],
    'points, 1k': () => [DataSeries(data: cloud(1000))],
    'points, 20k': () => [DataSeries(data: cloud(20000))],
    'heatmap': () => [HeatmapSeries(expression: 'sin(x*a)*cos(y)')],
    'contour lines': () => [ContourSeries(expression: 'sin(x*a)*cos(y)')],
    'contour bands': () => [
      ContourSeries(expression: 'sin(x*a)*cos(y)', filled: true),
    ],
    'implicit curve': () => [ImplicitSeries(expression: 'x^3 + y^3 - 6*a*x*y')],
    'inequality': () => [ImplicitSeries(expression: 'y > sin(a*x)')],
    'vector field': () => [
      VectorFieldSeries(dxExpression: '-y*a', dyExpression: 'x'),
    ],
    'slope field': () => [SlopeFieldSeries(expression: 'x*a - y')],
    'region between': () => [
      RegionBetweenSeries(
        upperExpression: 'sin(a*x) + 2',
        lowerExpression: 'cos(x) - 2',
      ),
    ],
    'regression, 1k': () => [RegressionSeries(data: wave(1000))],
    'histogram, 100 bins': () => [
      HistogramSeries(
        bins: [
          for (var i = 0; i < 100; i++)
            HistogramItem(
              min: -10 + i * 0.2,
              max: -9.8 + i * 0.2,
              height: 5 + 4 * math.sin(i / 9),
            ),
        ],
      ),
    ],
    'bars, 100': () => [
      BarChartSeries(
        bars: [
          for (var i = 0; i < 100; i++)
            BarChartItem(position: i / 5 - 10, length: math.sin(i / 9) * 8),
        ],
        barWidth: 0.15,
      ),
    ],
    'boxes, 40': () => [
      BoxPlotSeries(
        boxes: [
          for (var i = 0; i < 40; i++)
            BoxPlotItem(
              position: i / 2 - 10,
              min: -8,
              q1: -3 + i / 20,
              median: 0,
              q3: 3,
              max: 7,
            ),
        ],
      ),
    ],
    'dots, 1k': () => [
      DotPlotSeries(
        dots: [
          for (var i = 0; i < 1000; i++)
            DotPlotItem(value: (i % 50) / 2.5 - 10, stack: i ~/ 50 + 1),
        ],
      ),
    ],
    '60 shapes': () => [
      for (var i = 0; i < 20; i++) ...[
        CircleSeries(center: around(i - 10, 2), radius: '1'),
        SegmentSeries(start: around(i - 10, -4), end: around(i - 8, 4)),
        PolygonSeries(
          vertices: [around(i - 10, -5), around(i - 9, -7), around(i - 11, -8)],
        ),
      ],
    ],
    '200 labels': () => [
      for (var i = 0; i < 200; i++)
        TextSeries(
          text: 'P$i',
          position: around((i % 20) - 10.0, (i ~/ 20) * 2 - 9.0),
        ),
    ],
  };

  double median(List<double> values) => (values..sort())[values.length ~/ 2];

  debugPrint(
    'BENCH ${'scene'.padRight(22)}'
    '${['first', 'pan', 'zoom', 'rest', 'param', 'hover', 'raster'].map((name) => name.padLeft(8)).join()}',
  );
  for (final MapEntry(key: name, value: build) in scenes.entries) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final spec = PlotSpec(series: build());
      final controller = PlotController();
      addTearDown(controller.dispose);

      Widget plot(double a) => MaterialApp(
        home: Plot(
          controller: controller,
          viewport: const ViewportSpec.square(10),
          spec: spec,
          parameters: PlotParameters({'a': a}),
        ),
      );

      Future<double> frame([Duration time = Duration.zero]) async {
        final watch = Stopwatch()..start();
        await tester.pump(time);
        return watch.elapsedMicroseconds / 1000;
      }

      Future<double> frames(int count, void Function(int i) change) async {
        final times = <double>[];
        for (var i = 0; i < count + 10; i++) {
          change(i);
          final time = await frame(const Duration(milliseconds: 16));
          // The first ones still compile.
          if (i >= 10) times.add(time);
        }
        return median(times);
      }

      // The page itself is not part of the measurement.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      final watch = Stopwatch()..start();
      await tester.pumpWidget(plot(1));
      final first = watch.elapsedMicroseconds / 1000;
      await tester.pumpAndSettle();

      final pan = await frames(
        40,
        (i) => controller.mutatePanZoom((_) => PanZoom(panX: 0.05 * i)),
      );
      final zoom = await frames(
        40,
        (i) => controller.mutatePanZoom((_) => PanZoom(zoom: 1 + 0.02 * i)),
      );
      // The exact frame that comes 120 ms after the last move.
      final rests = <double>[];
      for (var i = 0; i < 5; i++) {
        controller.mutatePanZoom((_) => PanZoom(panX: 1.0 + i));
        await tester.pump(const Duration(milliseconds: 16));
        rests.add(await frame(const Duration(milliseconds: 150)));
      }
      final rest = median(rests);
      controller.mutatePanZoom((_) => const PanZoom());
      await tester.pumpAndSettle();

      final times = <double>[];
      for (var i = 0; i < 40; i++) {
        final watch = Stopwatch()..start();
        await tester.pumpWidget(
          plot(1 + 0.01 * i),
          duration: const Duration(milliseconds: 16),
        );
        if (i >= 10) times.add(watch.elapsedMicroseconds / 1000);
      }
      final parameter = median(times);
      await tester.pumpAndSettle();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(200, 300));
      addTearDown(mouse.removePointer);
      final hovers = <double>[];
      for (var i = 0; i < 40; i++) {
        final watch = Stopwatch()..start();
        await mouse.moveTo(Offset(200 + 5.0 * i, 300 + i % 7));
        await tester.pump(const Duration(milliseconds: 16));
        if (i >= 10) hovers.add(watch.elapsedMicroseconds / 1000);
      }
      final hover = median(hovers);

      final layer =
          // ignore: invalid_use_of_protected_member
          tester.binding.renderViews.first.layer! as OffsetLayer;
      final raster = await tester.runAsync(() async {
        final times = <double>[];
        for (var i = 0; i < 7; i++) {
          final watch = Stopwatch()..start();
          final image = await layer.toImage(Offset.zero & size);
          await image.toByteData();
          times.add(watch.elapsedMicroseconds / 1000);
          image.dispose();
        }
        return median(times);
      });

      final numbers = [first, pan, zoom, rest, parameter, hover, raster!];
      debugPrint(
        'BENCH ${name.padRight(22)}'
        '${numbers.map((time) => time.toStringAsFixed(1).padLeft(8)).join()}',
      );
      expect(controller.diagnostic, isNull);
      expect(tester.takeException(), isNull);
    });
  }
}
