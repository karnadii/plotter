// Styling a series must not change what it *does*. `SeriesStyle.showPois` is
// tri-state (null = follow PlotInteraction.poiVisibility) so that a colour, width
// or opacity never silently switches a series' points of interest off.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

bool _visible(PlotSeries s, PoiVisibility mode, {PlotSeries? selected}) =>
    PlotPainterUtils.isPoiVisible(s, mode, [?selected]);

void main() {
  group('showPois', () {
    FunctionSeries f({
      Color? color,
      double? lineWidth,
      List<double>? dash,
      SeriesStyle? style,
    }) => FunctionSeries(
      expression: 'x^2 - 1',
      color: color,
      lineWidth: lineWidth,
      dashPattern: dash,
      style: style,
    );

    test('is unset by default', () {
      expect(const SeriesStyle().showPois, isNull);
      expect(const SeriesStyle(showPois: false).showPois, isFalse);
    });

    test('styling a series does not change its POI visibility (always)', () {
      final variants = <String, FunctionSeries>{
        'plain': f(),
        'colour shortcut': f(color: Colors.red),
        'width shortcut': f(lineWidth: 3),
        'dash shortcut': f(dash: const [4, 2]),
        'style: opacity': f(style: const SeriesStyle(opacity: 0.5)),
        'style: colour': f(style: const SeriesStyle(color: Colors.red)),
        'style: everything but POIs': f(
          style: const SeriesStyle(
            color: Colors.red,
            lineWidth: 2,
            opacity: 0.8,
            showIntersections: true,
          ),
        ),
      };
      variants.forEach((name, series) {
        expect(
          _visible(series, PoiVisibility.always),
          isTrue,
          reason: '$name: an unspecified showPois follows the plot-wide mode',
        );
      });
    });

    test('an explicit value still wins in either direction', () {
      expect(
        _visible(
          f(style: const SeriesStyle(showPois: false)),
          PoiVisibility.always,
        ),
        isFalse,
      );
      expect(
        _visible(
          f(style: const SeriesStyle(showPois: true)),
          PoiVisibility.always,
        ),
        isTrue,
      );
    });

    test('the other plot-wide modes are unaffected by styling', () {
      final styled = f(style: const SeriesStyle(color: Colors.red));
      expect(_visible(styled, PoiVisibility.none), isFalse);
      expect(_visible(styled, PoiVisibility.onSelected), isFalse);
      expect(
        _visible(styled, PoiVisibility.onSelected, selected: styled),
        isTrue,
      );
    });
  });

  group('PlotAreaFill.copyWith', () {
    test('can clear the fill colour, and omitted keeps it', () {
      final fill = PlotAreaFill(fillColor: Colors.blue, fillOpacity: 0.4);
      expect(fill.copyWith().fillColor, Colors.blue);
      expect(fill.copyWith(clearFillColor: true).fillColor, isNull);
      expect(fill.copyWith(fillColor: Colors.red).fillColor, Colors.red);
      expect(fill.copyWith(fillOpacity: 0.1).fillColor, Colors.blue);
    });
  });
}
