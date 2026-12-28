import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// 2.6 (High): the painted data area must announce itself to
/// screen readers. Before the fix, TalkBack / VoiceOver saw the
/// `RepaintBoundary` holding grid + axes + series as a blank
/// rectangle.
void main() {
  group('Plot data-area Semantics', () {
    Semantics findDataAreaSemantics(WidgetTester tester) {
      return tester.widget<Semantics>(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.container &&
              (w.properties.label?.contains('Plot') ?? false),
        ),
      );
    }

    testWidgets('painted data area exposes a labeled Semantics node', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [FunctionSeries(expression: 'x', label: 'line a')],
                ),
                viewport: const ViewportSpec(
                  xMin: -10,
                  xMax: 10,
                  yMin: -10,
                  yMax: 10,
                  lockAspectRatio: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 50));

      final node = tester.getSemantics(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.container &&
              (w.properties.label?.contains('Plot') ?? false),
        ),
      );
      expect(node.label, contains('Plot'));
      expect(node.value, contains('X from -10 to 10'));
      expect(node.value, contains('Y from -10 to 10'));
      expect(node.value, contains('line a'));
    });

    testWidgets('the name includes the configured title when set', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [FunctionSeries(expression: 'x')],
                  title: 'My chart',
                ),
                viewport: const ViewportSpec(
                  xMin: 0,
                  xMax: 5,
                  yMin: 0,
                  yMax: 5,
                  lockAspectRatio: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 50));

      final dataArea = findDataAreaSemantics(tester);
      expect(dataArea.properties.label, 'Plot: My chart');
    });

    test('plotSemanticsValue renders the English fallback verbatim', () {
      // Direct probe of the default renderer — no widget tree, no
      // Localizations ancestor. Pins the spoken sentence so future
      // tweaks to the formatting have to update the test on purpose.
      const loc = _EnProbe();
      expect(loc.plotSemanticsRange('X', '-10', '10'), 'X from -10 to 10');
      expect(
        loc.plotSemanticsValue(
          view: 'X from -10 to 10, Y from -10 to 10',
          seriesLabels: const ['sin(x)', 'x^2'],
        ),
        'X from -10 to 10, Y from -10 to 10. '
        'Showing 2 series: sin(x), x^2.',
      );
      expect(
        loc.plotSemanticsValue(
          view: 'X from 0 to 1, Y from 0 to 1',
          seriesLabels: const [],
        ),
        'X from 0 to 1, Y from 0 to 1. No series.',
      );
    });
  });
}

class _EnProbe extends PlotLocalizations {
  const _EnProbe();

  @override
  String poiKindLabel(PoiKind kind) => switch (kind) {
    PoiKind.root => 'Root',
    PoiKind.yIntercept => 'y-intercept',
    PoiKind.minimum => 'Minimum',
    PoiKind.maximum => 'Maximum',
    PoiKind.intersection => 'Intersection',
    PoiKind.inflection => 'Inflection',
    PoiKind.asymptote => 'Asymptote',
  };
}
