import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/constants.dart';
import 'package:plotter/src/core/contrast.dart';
import 'package:plotter/src/rendering/axes/axes_renderer.dart';
import 'package:plotter/src/widgets/static_canvas_layer.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';
import 'package:plotter/src/widgets/overlays/expression_legend.dart';
import 'package:plotter/src/widgets/overlays/legend_row.dart';
import 'package:plotter/src/widgets/overlays/overlay_button.dart';

void main() {
  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(400, 600),
    List<PlotSeries>? series,
    PlotTheme? theme,
    bool boldText = false,
    GlobalKey? key,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(boldText: boldText),
          child: Center(
            child: SizedBox.fromSize(
              size: size,
              child: RepaintBoundary(
                key: key,
                child: Plot(
                  theme: theme,
                  spec: PlotSpec(
                    series:
                        series ??
                        [
                          FunctionSeries(expression: 'x'),
                          FunctionSeries(expression: 'x^2'),
                        ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Iterable<Size> sizesIn<T extends Widget>(WidgetTester tester) => tester
      .widgetList(
        find.descendant(
          of: find.byType(T),
          matching: find.byType(OverlayButton),
        ),
      )
      .map((button) => tester.getSize(find.byWidget(button)));

  group('something to press is large enough', () {
    for (final (platform, button, row) in [
      (TargetPlatform.android, 48.0, 36.0),
      (TargetPlatform.iOS, 44.0, 36.0),
      (TargetPlatform.linux, 32.0, 24.0),
    ]) {
      testWidgets('on ${platform.name}', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        await show(tester);
        expect(sizesIn<ControlDock>(tester), hasLength(6));
        expect(sizesIn<ControlDock>(tester).toSet(), {Size.square(button)});
        expect(sizesIn<ExpressionLegend>(tester).map((s) => s.height).toSet(), {
          row,
        });
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('and smaller where the plot has no room', (tester) async {
      for (final (size, smallest) in const [
        (Size(360, 300), 40.0),
        (Size(300, 160), 40.0),
        (Size(200, 100), 32.0),
      ]) {
        await show(tester, size: size);
        for (final button in sizesIn<ControlDock>(tester)) {
          expect(button.width, inInclusiveRange(smallest, 48), reason: '$size');
          expect(button.width, button.height);
        }
        expect(tester.takeException(), isNull);
      }
      // One column is easier to use than two.
      await show(tester, size: const Size(360, 300));
      final dock = tester.getSize(find.byType(ControlDock));
      expect(dock.width, lessThan(56));
    });

    testWidgets('all rows of a legend are in sight before they grow', (
      tester,
    ) async {
      await show(
        tester,
        size: const Size(360, 260),
        series: [
          for (var i = 0; i < 4; i++)
            FunctionSeries(expression: 'x + $i', label: 'line $i'),
        ],
      );
      final legend = tester.getRect(find.byType(ExpressionLegend));
      final last = tester.getRect(find.byType(LegendRow).last);
      expect(last.bottom, lessThanOrEqualTo(legend.bottom));
      expect(last.height, inInclusiveRange(24, 36));
    });

    testWidgets('unless the theme says how large', (tester) async {
      await show(
        tester,
        theme: const PlotTheme(controlDock: ControlDockStyle(buttonSize: 28)),
      );
      expect(sizesIn<ControlDock>(tester).toSet(), {const Size.square(28)});
    });
  });

  group('contrast', () {
    test('goes from none to black on white', () {
      expect(contrastRatio(Colors.white, Colors.white), 1);
      expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.1));
      expect(
        contrastRatio(Colors.black.withValues(alpha: 0), Colors.white),
        1,
        reason: 'what is seen through counts as well',
      );
    });

    test('every color of the palette stands out from the plot', () {
      for (final theme in [PlotTheme.light(), PlotTheme.dark()]) {
        for (final color in PlotConstants.defaultColorPalette) {
          expect(
            contrastRatio(color, theme.backgroundColor),
            greaterThan(3),
            reason: '$color',
          );
        }
        expect(
          contrastRatio(theme.focusColor, theme.backgroundColor),
          greaterThan(3),
        );
        expect(
          contrastRatio(theme.axisColor, theme.backgroundColor),
          greaterThan(4.5),
        );
      }
    });
  });

  group('the sample in the legend', () {
    /// The pixels of the sample of [series], on a white legend.
    Future<List<List<Color>>> sampleOf(
      WidgetTester tester,
      PlotSeries series,
    ) async {
      final key = GlobalKey();
      await show(tester, series: [series], theme: PlotTheme.light(), key: key);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = (await tester.runAsync(boundary.toImage))!;
      final bytes = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawStraightRgba),
      ))!;
      final sample = find.descendant(
        of: find.byType(LegendRow),
        matching: find.byType(CustomPaint),
      );
      final area = tester
          .getRect(sample)
          .shift(-tester.getTopLeft(find.byType(Plot)));
      Color at(int x, int y) {
        final i = (y * image.width + x) * 4;
        return Color.fromARGB(
          255,
          bytes.getUint8(i),
          bytes.getUint8(i + 1),
          bytes.getUint8(i + 2),
        );
      }

      return [
        for (var y = area.top.round(); y < area.bottom.round(); y++)
          [
            for (var x = area.left.round(); x < area.right.round(); x++)
              at(x, y),
          ],
      ];
    }

    bool isBlue(Color color) => color.b > 0.7 && color.r < 0.4;

    testWidgets('shows the dashes of a line', (tester) async {
      final rows = await sampleOf(
        tester,
        FunctionSeries(
          expression: 'x',
          color: Colors.blue,
          dashPattern: const [6, 4],
        ),
      );
      final middle = rows[rows.length ~/ 2].map(isBlue).toList();
      var dashes = 0;
      for (var x = 0; x < middle.length; x++) {
        if (middle[x] && (x == 0 || !middle[x - 1])) dashes++;
      }
      expect(dashes, 2);
      expect(rows.first.any(isBlue), isFalse, reason: 'it is a line');
    });

    testWidgets('shows the marker of single points', (tester) async {
      final rows = await sampleOf(
        tester,
        DataSeries(
          data: const [Offset(1, 1), Offset(2, 2)],
          color: Colors.blue,
          style: const SeriesStyle(pointShape: PointShape.triangle),
        ),
      );
      int width(List<Color> row) => row.where(isBlue).length;
      // A triangle gets wider towards its base.
      expect(width(rows[6]), greaterThan(width(rows[2]) + 2));
    });

    testWidgets('is a patch of color for anything else', (tester) async {
      final rows = await sampleOf(
        tester,
        FunctionSeries(expression: 'x', color: Colors.blue),
      );
      expect(rows, hasLength(10));
      for (final row in rows.sublist(2, 8)) {
        expect(row.every(isBlue), isTrue);
      }
    });

    testWidgets('has an outline when it would not be seen', (tester) async {
      final white = await sampleOf(
        tester,
        FunctionSeries(expression: 'x', color: Colors.white),
      );
      final edge = white[5].first;
      expect(contrastRatio(edge, white[5][5]), greaterThan(2));
    });
  });

  testWidgets('bold text reaches the canvas', (tester) async {
    final config = ResolvedConfig(boldText: true);
    expect(config.textStyle().fontWeight, FontWeight.bold);
    expect(config.titleTextStyle.fontWeight, FontWeight.bold);
    expect(ResolvedConfig().textStyle().fontWeight, isNull);
    expect(config, isNot(ResolvedConfig()));

    for (final isBold in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(boldText: isBold),
            child: Plot(spec: PlotSpec(series: const [])),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final canvas = tester.widget<ChromeCanvasLayer>(
        find.byType(ChromeCanvasLayer),
      );
      expect(canvas.config.boldText, isBold);
    }
  });

  test('an axis title that is too long ends before the buttons', () async {
    const buttons = Rect.fromLTWH(256, 40, 56, 310);
    const marked = TextStyle(color: Color(0xFFFF00FF));
    final recorder = ui.PictureRecorder();
    AxesRenderer.drawAxisTitles(
      Canvas(recorder),
      PlotRenderContext(
        ResolvedConfig(
          viewport: const ViewportSpec.square(10, lockAspectRatio: false),
          xAxis: const AxisStyle(
            title: 'Speed in kilometers per hour',
            titleStyle: marked,
          ),
        ),
        const PanZoom(),
        const Size(320, 560),
      ),
      covered: const [buttons],
    );
    final image = await recorder.endRecording().toImage(320, 560);
    final bytes = (await image.toByteData())!;
    var (left, behind) = (0, 0);
    for (var y = 0; y < 560; y++) {
      for (var x = 0; x < 320; x++) {
        if (bytes.getUint32((y * 320 + x) * 4) != 0xFF00FFFF) continue;
        final isBehind = buttons.contains(Offset(x.toDouble(), y.toDouble()));
        isBehind ? behind++ : left++;
      }
    }
    expect(behind, 0);
    expect(left, greaterThan(1000));
  });

  group('an axis title stays clear of the legend and the buttons', () {
    /// How many pixels of the two titles can be seen.
    Future<int> seen(
      WidgetTester tester,
      Size size, {
      required bool isBare,
    }) async {
      const marked = TextStyle(color: Color(0xFFFF00FF));
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.fromSize(
              size: size,
              child: RepaintBoundary(
                key: key,
                child: Plot(
                  viewport: const ViewportSpec(
                    xMin: 0,
                    xMax: 10,
                    yMin: -5,
                    yMax: 5,
                    lockAspectRatio: false,
                  ),
                  xAxis: const AxisStyle(title: 'time', titleStyle: marked),
                  yAxis: const AxisStyle(title: 'up', titleStyle: marked),
                  theme: isBare
                      ? const PlotTheme(legend: LegendStyle.hidden)
                      : const PlotTheme(),
                  dockItems: isBare ? const [] : null,
                  spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = (await tester.runAsync(boundary.toImage))!;
      final bytes = (await tester.runAsync(image.toByteData))!;
      var count = 0;
      for (var i = 0; i < bytes.lengthInBytes; i += 4) {
        if (bytes.getUint32(i) == 0xFF00FFFF) count++;
      }
      return count;
    }

    for (final size in const [Size(600, 400), Size(400, 420)]) {
      testWidgets('at $size', (tester) async {
        final bare = await seen(tester, size, isBare: true);
        expect(bare, greaterThan(400));
        expect(await seen(tester, size, isBare: false), bare);
      });
    }
  });
}
