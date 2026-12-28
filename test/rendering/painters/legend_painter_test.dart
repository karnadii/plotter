import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/legend_painter.dart';

/// The boxes that a legend draws, in the order in which it draws them.
final class _Recorder implements Canvas {
  final patches = <RRect>[];
  final texts = <Offset>[];
  final scales = <double>[];

  @override
  void drawRRect(RRect rrect, Paint paint) {
    if (paint.style == PaintingStyle.fill) patches.add(rrect);
  }

  @override
  void drawParagraph(Object paragraph, Offset offset) => texts.add(offset);

  @override
  void scale(double sx, [double? sy]) => scales.add(sx);

  @override
  void noSuchMethod(Invocation invocation) {}
}

FunctionSeries _named(String name) =>
    FunctionSeries(expression: 'x', label: name);

const _frame = PlotFrame(series: [], revision: 0);

LegendPainter _legend(
  List<PlotSeries> series, {
  Size room = const Size(600, 400),
  bool isWide = false,
  TextDirection textDirection = TextDirection.ltr,
  ResolvedConfig? config,
}) {
  final painter = LegendPainter(
    series,
    config ?? ResolvedConfig(),
    room: room,
    isWide: isWide,
    textDirection: textDirection,
  );
  addTearDown(painter.dispose);
  return painter;
}

_Recorder _paint(LegendPainter legend) {
  final canvas = _Recorder();
  legend.paint(canvas, Offset.zero, _frame);
  return canvas;
}

void main() {
  final five = [for (var i = 0; i < 5; i++) _named('Line $i')];

  test('is one column where there is the height for it', () {
    final canvas = _paint(_legend(five));
    expect({for (final patch in canvas.patches) patch.left}, hasLength(1));
    expect({for (final patch in canvas.patches) patch.top}, hasLength(5));
    expect(canvas.scales, [1]);
  });

  test('gets more columns where it is too high', () {
    final one = _legend(five).size;
    final two = _legend(five, room: Size(600, one.height * 0.7));
    final canvas = _paint(two);
    expect({for (final patch in canvas.patches) patch.left}, hasLength(2));
    expect(two.size.height, lessThanOrEqualTo(one.height * 0.7));
    expect(canvas.scales, [1]);
  });

  test('a wide one is one row where there is the width for it', () {
    final row = _legend(five, isWide: true);
    expect({for (final p in _paint(row).patches) p.top}, hasLength(1));

    final rows = _legend(
      five,
      isWide: true,
      room: Size(row.size.width - 1, 400),
    );
    expect({for (final p in _paint(rows).patches) p.top}, hasLength(2));
  });

  test('is made smaller where nothing else helps', () {
    final legend = _legend(five, room: const Size(60, 20));
    expect(legend.size.width, lessThanOrEqualTo(60.001));
    expect(legend.size.height, lessThanOrEqualTo(20.001));
    expect(_paint(legend).scales.single, lessThan(1));
  });

  test('a long name ends in an ellipsis', () {
    final legend = _legend([
      _named('A name that is much too long' * 5),
    ], room: const Size(120, 400));
    expect(legend.size.width, lessThanOrEqualTo(120));
    expect(_paint(legend).scales, [1]);
  });

  test('is empty without a name or without room', () {
    expect(_legend(const []).size, Size.zero);
    expect(_legend(five, room: Size.zero).size, Size.zero);
    expect(_legend(five, room: const Size(-10, 50)).size, Size.zero);
    expect(_paint(_legend(five, room: Size.zero)).patches, isEmpty);
  });

  test('is mirrored for a reader from right to left', () {
    final left = _legend(five, isWide: true);
    final right = _legend(five, isWide: true, textDirection: TextDirection.rtl);
    expect(right.size, left.size);
    final patches = _paint(right).patches;
    // The first series is on the right, and its patch is at the right end.
    expect(patches.first.right, lessThan(right.size.width / 3));
    expect(patches.last.right, closeTo(right.size.width, 0.01));
    expect(_paint(right).texts.last.dx, lessThan(patches.last.left));
  });

  test('follows the text size and the names of the reader', () {
    final plain = _legend([_named('Line')]).size;
    final large = _legend([
      _named('Line'),
    ], config: ResolvedConfig(textScaler: const TextScaler.linear(2))).size;
    expect(large.height, greaterThan(plain.height * 1.5));

    final unnamed = FunctionSeries(expression: 'x');
    final named = _legend([
      unnamed,
    ], config: ResolvedConfig(localizations: const _LongNames())).size;
    expect(named.width, greaterThan(_legend([unnamed]).size.width * 2));
  });

  test('leaves room for a color scale only when the theme shows it', () {
    final heat = HeatmapSeries(expression: 'x');
    final shown = _legend([heat]).size;
    final hidden = _legend(
      [heat],
      config: ResolvedConfig(
        theme: PlotTheme.light().copyWith(
          legend: const LegendStyle(showColorScale: false),
        ),
      ),
    ).size;
    expect(shown.height, greaterThan(hidden.height + 15));
  });

  test('writes the numbers of a color scale as the reader does', () {
    final heat = HeatmapSeries(expression: 'x', minZ: -1.5, maxZ: 2.25);
    final reader = _Reader();
    final legend = _legend([
      heat,
    ], config: ResolvedConfig(localizations: reader));
    final canvas = _paint(legend);
    expect(reader.numbers, ['-1.5', '2.25']);
    // The name, and then the numbers at both ends of the scale.
    expect(canvas.texts, hasLength(3));
    expect(canvas.texts[1].dx, lessThan(canvas.texts[2].dx));
    expect(canvas.texts[1].dy, canvas.texts[2].dy);
  });
}

final class _Reader extends PlotLocalizations {
  final numbers = <String>[];

  @override
  String localizeNumber(String number) {
    numbers.add(number);
    return number.replaceAll('.', ',');
  }
}

final class _LongNames extends PlotLocalizations {
  const _LongNames();

  @override
  String seriesName(PlotSeries series, int index) =>
      'Die Funktion mit der Nummer ${index + 1} in dieser Zeichnung';
}
