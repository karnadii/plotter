import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// The pixels of a picture, by their logical position.
final class _Pixels {
  _Pixels(this._bytes, this.width, this.height);

  final List<int> _bytes;
  final int width;
  final int height;

  Color at(int x, int y) {
    final i = 4 * (y * width + x);
    return Color.fromARGB(
      _bytes[i + 3],
      _bytes[i],
      _bytes[i + 1],
      _bytes[i + 2],
    );
  }

  /// Whether any pixel of [area] has [color].
  bool has(Color color, Rect area) {
    for (var y = area.top.toInt(); y < area.bottom; y++) {
      for (var x = area.left.toInt(); x < area.right; x++) {
        if (at(x, y) == color) return true;
      }
    }
    return false;
  }

  /// The number of the lowest row that the plot reaches with [color].
  int lowest(Color color) => [
    for (var y = 0; y < height; y++)
      if (has(color, Rect.fromLTWH(0, y.toDouble(), width.toDouble(), 1))) y,
  ].last;
}

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _size = Size(300, 200);

Future<_Pixels> _pixelsOf(ui.Image image) async {
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final pixels = _Pixels(
    bytes!.buffer.asUint8List(),
    image.width,
    image.height,
  );
  image.dispose();
  return pixels;
}

Future<_Pixels> _picture(
  WidgetTester tester,
  List<PlotSeries> series, {
  PlotImageLegend legend = PlotImageLegend.none,
  PlotTheme? theme,
  Size size = _size,
  double ratio = 1,
  TextDirection textDirection = TextDirection.ltr,
}) async {
  final pixels = await tester.runAsync(() async {
    return _pixelsOf(
      await PlotToImage.toUiImage(
        spec: PlotSpec(series: series),
        config: ResolvedConfig(
          viewport: const ViewportSpec(xMin: 0, xMax: 10, yMin: 0, yMax: 10),
          grid: PlotGrid.none,
          theme: theme ?? PlotTheme.light(),
        ),
        panZoom: const PanZoom(),
        sampler: SyncExpressionSampler(),
        size: size,
        devicePixelRatio: ratio,
        legend: legend,
        textDirection: textDirection,
      ),
    );
  });
  return pixels!;
}

/// A line at the top of the view, where no legend at the bottom can cover it.
FunctionSeries _line(Color color, {String? label, bool showInLegend = true}) =>
    FunctionSeries(
      expression: '9.5',
      color: color,
      label: label,
      showInLegend: showInLegend,
    );

void main() {
  testWidgets('has no legend unless you ask for one', (tester) async {
    final plain = await _picture(tester, [_line(_red)]);
    expect(plain.has(_red, const Rect.fromLTWH(0, 30, 300, 170)), isFalse);
    expect((plain.width, plain.height), (300, 200));
  });

  testWidgets('shows the legend where the theme puts it', (tester) async {
    PlotTheme at(AlignmentGeometry alignment) => PlotTheme.light().copyWith(
      legend: LegendStyle(
        position: PlotOverlayPosition.anchored(alignment: alignment),
      ),
    );
    Future<void> check(AlignmentGeometry alignment, Rect corner) async {
      final picture = await _picture(
        tester,
        [_line(_red)],
        legend: PlotImageLegend.inside,
        theme: at(alignment),
      );
      expect(picture.has(_red, corner), isTrue, reason: '$alignment');
    }

    await check(Alignment.bottomRight, const Rect.fromLTRB(150, 150, 300, 200));
    await check(Alignment.bottomLeft, const Rect.fromLTRB(0, 150, 100, 200));
    await check(
      AlignmentDirectional.bottomEnd,
      const Rect.fromLTRB(150, 150, 300, 200),
    );
  });

  testWidgets('a legend below takes its room from the plot', (tester) async {
    // This line would run along the bottom of the picture.
    final series = [
      FunctionSeries(expression: '0.2', color: _red, label: 'a'),
      _line(_green, label: 'b'),
    ];
    final plain = await _picture(tester, series);
    final below = await _picture(tester, series, legend: PlotImageLegend.below);
    expect((below.width, below.height), (300, 200));
    expect(plain.lowest(_red), greaterThan(190));

    // The plot ends above the legend, which has nothing but the names.
    final edge = [
      for (var y = 0; y < 200; y++)
        if (below.at(0, y) == _red) y,
    ].last;
    expect(edge, inInclusiveRange(140, 175));
    expect(
      below.has(_red, Rect.fromLTRB(20, edge + 8, 280, 200)),
      isTrue,
      reason: 'the patch of the red line',
    );
    expect(below.has(_green, Rect.fromLTRB(20, edge + 8, 280, 200)), isTrue);
    expect(below.at(2, 197), Colors.white);
  });

  testWidgets('leaves out what is hidden', (tester) async {
    const names = Rect.fromLTRB(0, 60, 300, 200);
    final picture = await _picture(tester, [
      _line(_red, showInLegend: false),
      _line(_green).copyWith(visible: false),
      _line(const Color(0xFF0000FF)),
    ], legend: PlotImageLegend.below);
    expect(picture.has(_red, names), isFalse);
    expect(picture.has(_green, names), isFalse);
    expect(picture.has(const Color(0xFF0000FF), names), isTrue);
  });

  testWidgets('without a name to show, a legend below takes no room', (
    tester,
  ) async {
    final series = [
      FunctionSeries(expression: '0.2', color: _red, showInLegend: false),
    ];
    final plain = await _picture(tester, series);
    for (final legend in PlotImageLegend.values) {
      final picture = await _picture(tester, series, legend: legend);
      expect(picture.lowest(_red), plain.lowest(_red), reason: '$legend');
    }
  });

  testWidgets('shows the colors of a heatmap', (tester) async {
    final picture = await _picture(tester, [
      HeatmapSeries(
        expression: 'x',
        colors: const [_red, Color(0xFF0000FF)],
        label: 'Heat',
      ),
    ], legend: PlotImageLegend.below);
    // The purple in the middle of the scale, below the plot.
    var middle = 0;
    for (var y = 150; y < 200; y++) {
      final color = picture.at(150, y);
      if ((color.r - color.b).abs() < 0.05 && color.g < 0.05) middle++;
    }
    expect(middle, greaterThanOrEqualTo(5));
  });

  testWidgets('a legend that is too long is made smaller', (tester) async {
    final series = [
      for (var i = 0; i < 60; i++)
        FunctionSeries(
          expression: '9.5',
          color: i == 59 ? _green : _red,
          label: 'Series number $i',
        ),
    ];
    for (final legend in [PlotImageLegend.inside, PlotImageLegend.below]) {
      final picture = await _picture(tester, series, legend: legend, ratio: 4);
      expect(
        picture.has(_green, const Rect.fromLTRB(0, 200, 1200, 800)),
        isTrue,
        reason: 'the last one is there in $legend',
      );
    }
  });

  testWidgets('a tiny picture is no trouble', (tester) async {
    for (final legend in PlotImageLegend.values) {
      for (final size in const [Size(1, 1), Size(10, 40), Size(40, 10)]) {
        final picture = await _picture(
          tester,
          [_line(_red)],
          legend: legend,
          size: size,
        );
        expect((picture.width, picture.height), (size.width, size.height));
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a controller gives a picture in another theme', (tester) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.fromSize(
            size: _size,
            child: Plot(
              spec: PlotSpec(series: [_line(_red, label: 'Line')]),
              viewport: const ViewportSpec(
                xMin: 0,
                xMax: 10,
                yMin: 0,
                yMax: 10,
              ),
              theme: PlotTheme.dark(),
              controller: controller,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<_Pixels> picture({
      PlotTheme? theme,
      PlotImageLegend legend = PlotImageLegend.none,
    }) async {
      final pixels = await tester.runAsync(
        () async =>
            _pixelsOf(await controller.toImage(theme: theme, legend: legend)),
      );
      return pixels!;
    }

    final dark = await picture();
    expect((dark.width, dark.height), (300, 200));
    expect(dark.at(150, 101).computeLuminance(), lessThan(0.05));

    final paper = await picture(
      theme: PlotTheme.print(),
      legend: PlotImageLegend.below,
    );
    expect(paper.at(1, 197), Colors.white);
    expect(paper.has(_red, const Rect.fromLTRB(0, 60, 300, 200)), isTrue);

    // The picture changes nothing on the screen.
    expect(tester.widget<Plot>(find.byType(Plot)).theme, PlotTheme.dark());
    expect(tester.takeException(), isNull);
  });

  testWidgets('a controller gives a PNG', (tester) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Plot(
          spec: PlotSpec(series: [_line(_red)]),
          controller: controller,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final size = await tester.runAsync(() async {
      final bytes = await controller.toPng(
        size: const Size(120, 80),
        devicePixelRatio: 2,
        legend: PlotImageLegend.inside,
      );
      expect(bytes!.take(4), [0x89, 0x50, 0x4E, 0x47]);
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      final size = (image.width, image.height);
      image.dispose();
      codec.dispose();
      return size;
    });
    expect(size, (240, 160));
  });
}
