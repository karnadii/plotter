import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/latex_annotation_layer.dart';

void main() {
  group('LatexAnnotation', () {
    test('props lists every field', () {
      const a = LatexAnnotation(x: 1, y: 2, latex: r'\frac{1}{2}');
      // x, y, latex, offset, fontSize, color, haloColor, haloWidth, rotation.
      expect(a.props.length, 9);
    });

    test('equal instances hash equal; mutating any field breaks equality', () {
      const base = LatexAnnotation(
        x: 1,
        y: 2,
        latex: r'a',
        offset: Offset.zero,
        fontSize: 16,
        color: Color(0xFF000000),
        haloColor: Color(0xFFFFFFFF),
        haloWidth: 3.0,
      );
      const twin = LatexAnnotation(
        x: 1,
        y: 2,
        latex: r'a',
        offset: Offset.zero,
        fontSize: 16,
        color: Color(0xFF000000),
        haloColor: Color(0xFFFFFFFF),
        haloWidth: 3.0,
      );
      const mutatedBg = LatexAnnotation(
        x: 1,
        y: 2,
        latex: r'a',
        offset: Offset.zero,
        fontSize: 16,
        color: Color(0xFF000000),
        haloColor: Color(0xFF000000), // swap
        haloWidth: 3.0,
      );
      const mutatedWidth = LatexAnnotation(
        x: 1,
        y: 2,
        latex: r'a',
        offset: Offset.zero,
        fontSize: 16,
        color: Color(0xFF000000),
        haloColor: Color(0xFFFFFFFF),
        haloWidth: 5.0,
      );
      expect(base, equals(twin));
      expect(base.hashCode, twin.hashCode);
      expect(base, isNot(equals(mutatedBg)), reason: 'backgroundColor');
      expect(base, isNot(equals(mutatedWidth)), reason: 'backgroundWidth');
    });

    test('backgroundColor defaults to null and backgroundWidth to 3.0', () {
      const a = LatexAnnotation(x: 0, y: 0, latex: 'x');
      expect(a.haloColor, isNull);
      expect(a.haloWidth, 3.0);
    });
  });

  group('LatexAnnotationLayer', () {
    testWidgets('renders nothing when builder is null', (tester) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LatexAnnotationLayer(
              annotations: const [LatexAnnotation(x: 0, y: 0, latex: r'a')],
              ctx: ctx,
              builder: null,
            ),
          ),
        ),
      );

      expect(find.byType(LatexAnnotationLayer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('invokes builder once per annotation', (tester) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      final seen = <LatexAnnotation>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LatexAnnotationLayer(
              annotations: const [
                LatexAnnotation(x: 0, y: 0, latex: r'a'),
                LatexAnnotation(x: 1, y: 1, latex: r'b'),
              ],
              ctx: ctx,
              builder: (context, a) {
                seen.add(a);
                return Text(a.latex);
              },
            ),
          ),
        ),
      );

      expect(seen, hasLength(2));
      expect(seen.map((a) => a.latex), [r'a', r'b']);
      expect(find.text(r'a'), findsOneWidget);
      expect(find.text(r'b'), findsOneWidget);
    });

    testWidgets('maps world coordinates to screen pixels', (tester) async {
      // (-1, -1) world → (0, 300) screen (top-left maps to bottom-left
      // because Flutter y grows downward).
      // (1, 1) world → (400, 0) screen.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LatexAnnotationLayer(
              annotations: const [
                LatexAnnotation(x: -1, y: -1, latex: r'a'),
                LatexAnnotation(x: 1, y: 1, latex: r'b'),
              ],
              ctx: ctx,
              builder: (context, a) => Text(a.latex),
            ),
          ),
        ),
      );

      // The two Text widgets must be laid out at opposite corners of
      // the body — far apart horizontally and vertically.
      final firstPos = tester.getTopLeft(find.text(r'a'));
      final secondPos = tester.getTopLeft(find.text(r'b'));
      expect(
        (firstPos.dx - secondPos.dx).abs(),
        greaterThan(100),
        reason: 'x=-1 and x=1 must be far apart horizontally',
      );
      expect(
        (firstPos.dy - secondPos.dy).abs(),
        greaterThan(100),
        reason: 'y=-1 and y=1 must be far apart vertically',
      );
    });

    testWidgets('builder receives backgroundColor and backgroundWidth', (
      tester,
    ) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));
      const halo = Color(0xFFFFFFFF);

      final captured = <(Color?, double)>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LatexAnnotationLayer(
              annotations: const [
                LatexAnnotation(
                  x: 0,
                  y: 0,
                  latex: 'x',
                  haloColor: halo,
                  haloWidth: 4.0,
                ),
                LatexAnnotation(x: 1, y: 1, latex: 'y'),
              ],
              ctx: ctx,
              builder: (context, a) {
                captured.add((a.haloColor, a.haloWidth));
                return Text(a.latex);
              },
            ),
          ),
        ),
      );

      expect(captured, hasLength(2));
      expect(captured[0].$1, equals(halo));
      expect(captured[0].$2, 4.0);
      // The second annotation left both fields at their defaults —
      // the builder is still expected to forward them (typically as
      // `null` / 3.0) to its renderer.
      expect(captured[1].$1, isNull);
      expect(captured[1].$2, 3.0);
    });
  });

  group('LatexAnnotation routed through annotations', () {
    final spec = PlotSpec(series: [FunctionSeries(expression: 'x')]);
    const latex = LatexAnnotation(x: 1, y: 1, latex: r'\alpha');
    final mixed = <PlotAnnotation>[
      const VerticalLineAnnotation(x: 0),
      latex,
      const TextAnnotation(x: 2, y: 2, text: 'plain'),
    ];

    Widget host(Widget plot) => MaterialApp(
      home: Scaffold(body: SizedBox(width: 400, height: 300, child: plot)),
    );

    testWidgets('Plot draws a LatexAnnotation from annotations', (
      tester,
    ) async {
      var built = 0;
      await tester.pumpWidget(
        host(
          Plot(
            spec: spec,
            annotations: mixed,
            latexBuilder: (context, a) {
              built++;
              return Text(a.latex);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(r'\alpha'), findsOneWidget);
      expect(built, greaterThan(0));
      // Only the LatexAnnotation reaches the builder, not its siblings.
      expect(find.text('plain'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StaticPlot draws it from the same list', (tester) async {
      await tester.pumpWidget(
        host(
          StaticPlot(
            spec: spec,
            annotations: mixed,
            latexBuilder: (context, a) => Text(a.latex),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(r'\alpha'), findsOneWidget);
    });

    testWidgets('without a builder it is dropped and nothing throws', (
      tester,
    ) async {
      await tester.pumpWidget(host(Plot(spec: spec, annotations: mixed)));
      await tester.pumpAndSettle();
      expect(find.byType(LatexAnnotationLayer), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a list with no LatexAnnotation adds no layer', (tester) async {
      await tester.pumpWidget(
        host(
          Plot(
            spec: spec,
            annotations: const [VerticalLineAnnotation(x: 0)],
            latexBuilder: (context, a) => Text(a.latex),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LatexAnnotationLayer), findsNothing);
    });
  });
}
