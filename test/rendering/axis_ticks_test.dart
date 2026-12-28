import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/axes/axes_renderer.dart';
import 'package:plotter/src/rendering/axes/axis_ticks.dart';
import 'package:plotter/src/rendering/grid/grid_renderer.dart';
import 'package:plotter/src/rendering/axes/label_renderer.dart';
import 'package:plotter/src/rendering/axes/tick_label_format.dart';

PlotRenderContext _context({
  required double xMin,
  required double xMax,
  required double yMin,
  required double yMax,
  Size size = const Size(400, 300),
  ScaleSpec scale = const ScaleSpec(),
  PlotGrid grid = PlotGrid.none,
  PlotTheme? theme,
  AxisStyle xAxis = const AxisStyle(),
  AxisStyle yAxis = const AxisStyle(),
  SecondaryAxisSpec? right,
  PanZoom panZoom = const PanZoom(),
  bool lock = false,
}) => PlotRenderContext(
  ResolvedConfig(
    viewport: ViewportSpec(
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      lockAspectRatio: lock,
    ),
    scale: scale,
    grid: grid,
    xAxis: xAxis,
    yAxis: yAxis,
    rightYAxis: right,
    theme: theme ?? PlotTheme.light(),
  ),
  panZoom,
  size,
);

List<String> _texts(PlotRenderContext ctx, PlotAxis axis) => [
  for (final label in LabelRenderer.placeLabels(ctx))
    if (label.axis == axis) label.text,
];

Future<ui.Image> _paint(Size size, void Function(Canvas canvas) draw) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
  draw(canvas);
  final picture = recorder.endRecording();
  addTearDown(picture.dispose);
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  addTearDown(image.dispose);
  return image;
}

void main() {
  group('labels on every kind of axis', () {
    test('a log axis labels each decade that has room', () {
      final ctx = _context(
        xMin: 1,
        xMax: 1e4,
        yMin: 1e-3,
        yMax: 1e3,
        scale: ScaleSpec.logLog,
      );
      expect(_texts(ctx, PlotAxis.x), ['10⁰', '10¹', '10²', '10³', '10⁴']);
      expect(_texts(ctx, PlotAxis.left), [
        '10⁻³',
        '10⁻²',
        '10⁻¹',
        '10⁰',
        '10¹',
        '10²',
        '10³',
      ]);
    });

    test('a log axis inside one decade still gets numbers', () {
      final ctx = _context(
        xMin: 2,
        xMax: 9,
        yMin: 20,
        yMax: 21,
        scale: ScaleSpec.logLog,
      );
      expect(_texts(ctx, PlotAxis.x), containsAll(['2', '4', '6', '9']));
      expect(_texts(ctx, PlotAxis.left).length, greaterThanOrEqualTo(3));
    });

    test('a log axis that starts at zero shows three decades', () {
      final ctx = _context(
        xMin: -5,
        xMax: -1,
        yMin: 0,
        yMax: 1000,
        scale: ScaleSpec.logLog,
      );
      expect(_texts(ctx, PlotAxis.left), ['10⁰', '10¹', '10²', '10³']);
      expect(ctx.xRange.min, closeTo(1, 1e-9));
      expect(ctx.xRange.max, closeTo(10, 1e-9));
    });

    test('the right axis keeps its labels when the left has none', () {
      final ctx = _context(
        xMin: 0,
        xMax: 10,
        yMin: 0,
        yMax: 10,
        yAxis: const AxisStyle(showTickLabels: false),
        right: const SecondaryAxisSpec(yMin: 0, yMax: 1000),
      );
      expect(_texts(ctx, PlotAxis.left), isEmpty);
      expect(_texts(ctx, PlotAxis.right), containsAll(['0', '400', '800']));
    });

    test('an axis that does not cross the other labels its own zero', () {
      final ctx = _context(xMin: 0, xMax: 10, yMin: 5, yMax: 9);
      expect(_texts(ctx, PlotAxis.x), contains('0'));
    });

    test('one shared zero stands at the crossing', () {
      final ctx = _context(xMin: -5, xMax: 5, yMin: -5, yMax: 5);
      final zeros = LabelRenderer.placeLabels(ctx).where((l) => l.text == '0');
      expect(zeros, hasLength(1));
    });

    test('padding moves the labels out of the plot area', () {
      final ctx = _context(
        xMin: 0,
        xMax: 10,
        yMin: 0,
        yMax: 10,
        theme: PlotTheme.light().copyWith(padding: const EdgeInsets.all(48)),
        right: const SecondaryAxisSpec(yMin: 0, yMax: 1),
      );
      final area = ctx.dataRect;
      for (final label in LabelRenderer.placeLabels(ctx)) {
        final outside = switch (label.axis) {
          PlotAxis.x => label.bounds.top >= area.bottom,
          PlotAxis.left => label.bounds.right <= area.left,
          PlotAxis.right => label.bounds.left >= area.right,
        };
        expect(outside, isTrue, reason: '${label.axis} ${label.text}');
      }
    });

    test('labels never overlap or leave the canvas', () {
      final random = math.Random(7);
      for (var i = 0; i < 400; i++) {
        final x = (random.nextDouble() - 0.5) * math.pow(10, i % 13 - 4);
        final y = (random.nextDouble() - 0.5) * math.pow(10, i % 11 - 4);
        final w = math.pow(10, i % 9 - 4) * (1 + random.nextDouble());
        final h = math.pow(10, i % 7 - 3) * (1 + random.nextDouble());
        final log = i % 5 == 0;
        final ctx = _context(
          xMin: log ? w.toDouble() : x,
          xMax: log ? w * 5000 : x + w,
          yMin: log ? h.toDouble() : y,
          yMax: log ? h * 700 : y + h,
          scale: log ? ScaleSpec.logLog : const ScaleSpec(),
          size: Size(120 + random.nextDouble() * 900, 80 + (i % 40) * 20),
          right: i.isEven ? const SecondaryAxisSpec(yMin: -3, yMax: 9) : null,
          panZoom: PanZoom(zoom: 1 + random.nextDouble() * 5),
        );
        final labels = LabelRenderer.placeLabels(ctx);
        final canvas = (Offset.zero & ctx.size).inflate(0.01);
        for (final (at, label) in labels.indexed) {
          expect(
            canvas.contains(label.bounds.topLeft) &&
                canvas.contains(label.bounds.bottomRight),
            isTrue,
            reason: 'case $i: "${label.text}" at ${label.bounds}',
          );
          for (final other in labels.skip(at + 1)) {
            final sameAxis = other.axis == label.axis;
            final corner = label.axis == PlotAxis.x && other.axis != PlotAxis.x;
            if (!sameAxis && !corner) continue;
            expect(
              label.bounds.overlaps(other.bounds),
              isFalse,
              reason: 'case $i: "${label.text}" and "${other.text}"',
            );
          }
        }
      }
    });

    test('neighbouring labels always read differently', () {
      for (final (min, span) in [
        (1e9, 1e4),
        (1234567.0, 0.5),
        (0.0, 1e-9),
        (0.0, 3e-4),
        (-2e12, 5e12),
        (99999.0, 2.0),
      ]) {
        final ctx = _context(
          xMin: min,
          xMax: min + span,
          yMin: 0,
          yMax: 1,
          size: const Size(1200, 300),
        );
        final texts = _texts(ctx, PlotAxis.x);
        expect(texts.length, greaterThan(2), reason: '$min + $span');
        expect(texts.toSet(), hasLength(texts.length), reason: '$texts');
      }
    });

    test('one axis uses one notation', () {
      final ctx = _context(xMin: 0, xMax: 1, yMin: 0, yMax: 1e6);
      final texts = _texts(ctx, PlotAxis.left);
      expect(texts, contains('1×10⁶'));
      expect(
        texts.where((t) => t != '0').every((t) => t.contains('×10')),
        isTrue,
        reason: '$texts',
      );
    });
  });

  group('right axis', () {
    const right = SecondaryAxisSpec(yMin: 0, yMax: 100);

    PlotRenderContext at(PanZoom panZoom) => _context(
      xMin: 0,
      xMax: 10,
      yMin: 0,
      yMax: 10,
      right: right,
      panZoom: panZoom,
    );

    test('stays tied to the left axis through zoom and pan', () {
      for (final panZoom in const [
        PanZoom(),
        PanZoom(zoom: 4),
        PanZoom(zoom: 0.25, panY: 3),
        PanZoom(zoom: 7, panX: -2, panY: -1.5),
      ]) {
        final ctx = at(panZoom);
        for (final value in [0.0, 2.5, 10.0]) {
          expect(
            ctx.mapYForAxis(value * 10, YAxisSide.right),
            closeTo(ctx.mapY(value), 1e-6),
            reason: '$panZoom at $value',
          );
        }
      }
    });

    test('reports the range it shows', () {
      final ctx = at(const PanZoom(zoom: 2, panY: 1));
      final left = ctx.yRangeFor(YAxisSide.left);
      final range = ctx.yRangeFor(YAxisSide.right);
      expect(range.min, closeTo(left.min * 10, 1e-9));
      expect(range.max, closeTo(left.max * 10, 1e-9));
    });
  });

  group('date axis', () {
    double ms(int year, [int month = 1, int day = 1, int hour = 0]) =>
        DateTime(year, month, day, hour).millisecondsSinceEpoch.toDouble();
    const dates = ScaleSpec(xAxisType: AxisType.dateTime);

    List<DateTime> ticks(double from, double to, {double width = 500}) => [
      for (final value in AxisTicks.of(
        _context(
          xMin: from,
          xMax: to,
          yMin: 0,
          yMax: 1,
          scale: dates,
          size: Size(width, 300),
        ),
        PlotAxis.x,
      ).major)
        DateTime.fromMillisecondsSinceEpoch(value.round()),
    ];

    test('months start on the first day of the month', () {
      final values = ticks(ms(2026), ms(2026, 12, 31));
      expect(values.length, greaterThan(3));
      for (final d in values) {
        expect((d.day, d.hour, d.minute), (1, 0, 0), reason: '$d');
      }
    });

    test('days start at local midnight', () {
      final values = ticks(ms(2026, 3, 1, 7), ms(2026, 3, 6, 5));
      expect(values.length, greaterThan(3));
      expect(values.every((d) => d.hour == 0 && d.minute == 0), isTrue);
    });

    test('years start in January', () {
      final values = ticks(ms(1990), ms(2030));
      expect(values.length, greaterThan(3));
      expect(values.every((d) => d.month == 1 && d.day == 1), isTrue);
    });

    test('a few hours tell the reader which day it is', () {
      final ctx = _context(
        xMin: ms(2026, 3, 1, 20),
        xMax: ms(2026, 3, 2, 4),
        yMin: 0,
        yMax: 1,
        scale: dates,
        size: const Size(700, 300),
      );
      final texts = _texts(ctx, PlotAxis.x);
      expect(texts, contains('03-02'));
      expect(texts, contains('02:00'));
    });

    test('dates against numbers ignore the aspect lock', () {
      final ctx = _context(
        xMin: ms(2026),
        xMax: ms(2027),
        yMin: 0,
        yMax: 5,
        scale: dates,
        lock: true,
      );
      expect(ctx.yRange.range, closeTo(5, 1e-9));
    });
  });

  group('drawing', () {
    test('a title shows on an axis without a spine', () async {
      const size = Size(300, 200);
      final ctx = _context(
        xMin: 0,
        xMax: 1,
        yMin: 0,
        yMax: 1,
        size: size,
        xAxis: const AxisStyle(
          title: 'Time',
          showSpine: false,
          showTickLabels: false,
          color: Colors.black,
        ),
        yAxis: const AxisStyle(showSpine: false, showTickLabels: false),
      );
      final image = await _paint(
        size,
        (canvas) => AxesRenderer.drawAxisTitles(canvas, ctx),
      );
      final bytes = (await image.toByteData())!.buffer.asUint8List();
      var ink = 0;
      for (var i = 0; i < bytes.length; i += 4) {
        if (bytes[i] < 128) ink++;
      }
      expect(ink, greaterThan(20));
    });

    test('a one-pixel grid line fills one pixel column', () async {
      const size = Size(301, 201);
      final ctx = _context(
        xMin: 0,
        xMax: 10,
        yMin: 0,
        yMax: 10,
        size: size,
        grid: const CartesianGrid(
          color: Colors.black,
          lineWidth: 1,
          showMinor: false,
        ),
        yAxis: const AxisStyle(step: 1000),
        xAxis: const AxisStyle(step: 3),
      );
      final image = await _paint(
        size,
        (canvas) => GridRenderer.drawGrid(canvas, ctx),
      );
      final bytes = (await image.toByteData())!.buffer.asUint8List();
      final row = [for (var x = 0; x < 301; x++) bytes[(100 * 301 + x) * 4]];
      final inked = [
        for (var x = 0; x < 301; x++)
          if (row[x] < 250) x,
      ];
      // A line between two pixels would smear over both of them.
      expect(inked, [0, 90, 180, 270]);
    });

    test('round grids turn cartesian on a log axis', () {
      for (final grid in const [PolarGrid(), IsometricGrid()]) {
        final log = _context(
          xMin: 1,
          xMax: 100,
          yMin: 1,
          yMax: 100,
          scale: ScaleSpec.logLog,
          grid: grid,
        );
        expect(GridRenderer.gridFor(log), isA<CartesianGrid>());
        final linear = _context(
          xMin: 1,
          xMax: 100,
          yMin: 1,
          yMax: 10,
          grid: grid,
        );
        expect(GridRenderer.gridFor(linear).runtimeType, grid.runtimeType);
        // Circles and 60° angles need equal units on both axes.
        expect(
          linear.xRange.range / linear.dataRect.width,
          closeTo(linear.yRange.range / linear.dataRect.height, 1e-9),
        );
      }
    });

    test('odd sizes and ranges stay safe', () {
      for (final size in const [
        Size.zero,
        Size(1, 1),
        Size(200, 200),
        Size(4000, 3),
      ]) {
        for (final (min, max) in const [
          (0.0, 1e-320),
          (0.0, 1e300),
          (-1e308, 1e308),
          (1e300, 1.0000001e300),
          (-5.0, -1.0),
        ]) {
          for (final scale in const [
            ScaleSpec(),
            ScaleSpec.logLog,
            ScaleSpec(xAxisType: AxisType.dateTime),
          ]) {
            final ctx = _context(
              xMin: min,
              xMax: max,
              yMin: min,
              yMax: max,
              size: size,
              scale: scale,
              right: const SecondaryAxisSpec(yMin: 0, yMax: 1e-300),
            );
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder);
            GridRenderer.drawGrid(canvas, ctx);
            LabelRenderer.drawLabels(canvas, ctx);
            AxesRenderer.drawAxisTitles(canvas, ctx);
            recorder.endRecording().dispose();
          }
        }
      }
    });
  });

  group('tick text', () {
    test('a rounded mantissa carries into the exponent', () {
      expect(PlotNumberFormatter.format(9.9999e8), '1×10⁹');
      expect(PlotNumberFormatter.format(1000000), '1×10⁶');
    });

    test('dates that DateTime cannot hold give no text', () {
      expect(formatTickValue(1e18, 1e17, AxisType.dateTime), '');
      expect(formatTickValue(double.nan, 1, AxisType.dateTime), '');
    });
  });
}
