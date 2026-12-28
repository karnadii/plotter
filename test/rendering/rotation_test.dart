import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/rotation.dart';
import 'package:plotter/src/widgets/overlays/latex_annotation_layer.dart';

/// Tests for the unified rotation contract across text-rendering
/// types: same convention (radians, clockwise), same pivot rule
/// per type, same helpers (`rotateAround` for canvas, `RotatedAt`
/// for widgets).
void main() {
  group('rotateAround (canvas helper)', () {
    test('zero-rotation closure still runs exactly once', () {
      var drew = 0;
      final canvas = Canvas(PictureRecorder());
      rotateAround(canvas, const Offset(50, 50), 0.0, () {
        drew++;
      });
      canvas.save();
      canvas.restore();
      expect(drew, 1);
    });

    test('non-zero rotation does not throw and runs the draw closure', () {
      var drew = 0;
      final canvas = Canvas(PictureRecorder());
      rotateAround(canvas, const Offset(50, 50), 1.5707963, () {
        drew++;
      });
      canvas.save();
      canvas.restore();
      expect(drew, 1);
    });
  });

  group('RotatedAt (widget helper)', () {
    testWidgets('zero rotation returns the child unchanged', (tester) async {
      const childKey = Key('rotatedAtChild');
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                RotatedAt(
                  pivot: Offset(50, 50),
                  rotation: 0.0,
                  child: SizedBox(key: childKey, width: 20, height: 10),
                ),
              ],
            ),
          ),
        ),
      );

      // With rotation == 0, RotatedAt still emits a Positioned
      // (so the layout shape doesn't churn when rotation toggles)
      // but no Transform wraps the child.
      expect(find.byType(RotatedAt), findsOneWidget);
      expect(find.byType(Positioned), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byKey(childKey),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
    });

    testWidgets('non-zero rotation wraps child in Transform.rotate', (
      tester,
    ) async {
      const childKey = Key('rotatedAtChild');
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                RotatedAt(
                  pivot: Offset(50, 50),
                  rotation: 1.5707963, // π/2
                  child: SizedBox(key: childKey, width: 20, height: 10),
                ),
              ],
            ),
          ),
        ),
      );

      // With rotation != 0, exactly one Transform wraps the child.
      expect(
        find.ancestor(
          of: find.byKey(childKey),
          matching: find.byType(Transform),
        ),
        findsOneWidget,
      );
      final positioned = tester.getTopLeft(find.byType(Positioned));
      expect(positioned.dx, 50);
      expect(positioned.dy, 50);
    });
  });

  group('TextAnnotation rotation', () {
    test('rotation field defaults to 0 and is in props', () {
      const a = TextAnnotation(x: 0, y: 0, text: 't');
      expect(a.rotation, 0.0);
      // TextAnnotation props: x, y, text, textStyle, offset, rotation, color.
      expect(a.props.length, 7);
    });

    test('mutating rotation breaks equality', () {
      const a = TextAnnotation(x: 0, y: 0, text: 't', rotation: 0.0);
      const b = TextAnnotation(x: 0, y: 0, text: 't', rotation: 0.0);
      const c = TextAnnotation(x: 0, y: 0, text: 't', rotation: 1.5707963);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('TextSeries rotation', () {
    test('rotation field defaults to 0 and is in props', () {
      final s = TextSeries(text: 't', position: PlotPoint('0', '0'));
      expect(s.rotation, 0.0);
      // 15: 9 own fields (incl. widgetOverlay, domainPredicate) + 6 base fields.
      expect(s.props.length, 15);
    });

    test('mutating rotation breaks equality', () {
      final a = TextSeries(
        text: 't',
        position: PlotPoint('0', '0'),
        rotation: 0.0,
      );
      final b = TextSeries(
        text: 't',
        position: PlotPoint('0', '0'),
        rotation: 0.0,
      );
      final c = TextSeries(
        text: 't',
        position: PlotPoint('0', '0'),
        rotation: 1.5707963,
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('LatexAnnotation rotation', () {
    testWidgets('rotated annotation wraps its builder output in Transform', (
      tester,
    ) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(200, 200));

      const childKey = Key('latexChild');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                LatexAnnotationLayer(
                  annotations: const [
                    LatexAnnotation(
                      x: 0,
                      y: 0,
                      latex: r'\pi',
                      rotation: 1.5707963, // π/2
                    ),
                  ],
                  ctx: ctx,
                  builder: (_, a) => const SizedBox(
                    key: childKey,
                    width: 30,
                    height: 12,
                    child: Text('x'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.ancestor(
          of: find.byKey(childKey),
          matching: find.byType(Transform),
        ),
        findsOneWidget,
      );
    });

    testWidgets('unrotated annotation does not wrap its builder output', (
      tester,
    ) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(200, 200));

      const childKey = Key('latexChild');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                LatexAnnotationLayer(
                  annotations: const [
                    LatexAnnotation(x: 0, y: 0, latex: r'\pi'),
                  ],
                  ctx: ctx,
                  builder: (_, a) => const SizedBox(
                    key: childKey,
                    width: 30,
                    height: 12,
                    child: Text('x'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Rotation == 0 → RotatedAt returns the child directly, so
      // no Transform wraps our keyed SizedBox.
      expect(
        find.ancestor(
          of: find.byKey(childKey),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
    });

    test('rotation field defaults to 0 and is in props', () {
      const a = LatexAnnotation(x: 0, y: 0, latex: r'\pi');
      expect(a.rotation, 0.0);
      // props count = 9 (x, y, latex, offset, fontSize, color, haloColor,
      // haloWidth, rotation).
      expect(a.props.length, 9);
    });

    test('mutating rotation breaks equality', () {
      const a = LatexAnnotation(x: 0, y: 0, latex: r'\pi');
      const b = LatexAnnotation(x: 0, y: 0, latex: r'\pi');
      const c = LatexAnnotation(x: 0, y: 0, latex: r'\pi', rotation: 0.785);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });
}
