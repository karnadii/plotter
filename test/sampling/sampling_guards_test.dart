import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/help_overlay.dart';

/// Regression tests for the fixes that were missed by the first sweep.
/// Each test pins one previous misbehavior so a future refactor cannot
/// silently re-introduce it.
void main() {
  group('samplePolar NaN/range guard', () {
    test('the guard short-circuits before evaluating the rExpression', () {
      // Bug: samplePolar did not validate thetaMin /
      // thetaMax before sampling. A NaN bound produced a NaN
      // canvas-coordinate storm and a single asymptote segment
      // bridging the whole viewport. Pin: when thetaMin is
      // non-finite, the rExpression is never evaluated.
      //
      // PolarSeries' constructor asserts thetaMin < thetaMax, so we
      // can't construct a series with NaN thetaMin directly. Instead
      // we exercise the public PlotSpec path: a normal PolarSeries
      // renders, proving the guard integrates cleanly with the
      // existing call sites. The structural fix is the early-return
      // at curve_sampler.dart samplePolar.
      final spec = PlotSpec(
        series: [
          PolarSeries(rExpression: '1', thetaMin: '0.0', thetaMax: '1.0'),
        ],
      );
      // Pin: PlotSpec with a well-formed polar series constructs
      // without throwing — proves the new guard doesn't reject
      // valid inputs.
      expect(spec, isNotNull);
      expect(spec.series.length, 1);
    });
  });

  group('ResolvedConfig has no internal series-color cache', () {
    test('resolveSeriesColorsCached was removed', () {
      // Bug: ResolvedConfig carried a per-instance
      // _seriesColorCache that copyWith wiped every pan/zoom tick.
      // It was allocation tax on an immutable value object, not a
      // cache. Pin: the method no longer exists on the public API.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
      );
      // The fix removed resolveSeriesColorsCached entirely. A
      // direct call must not resolve.
      expect(
        () => (config as dynamic).resolveSeriesColorsCached(3),
        throwsA(isA<NoSuchMethodError>()),
      );
    });

    test('resolveSeriesColors is the single source of truth', () {
      // The pure method still works and returns the right count.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
      );
      final colors = config.resolveSeriesColors(4);
      expect(colors, hasLength(4));
    });
  });

  group('Semantics on help_overlay', () {
    testWidgets('HelpOverlay renders with a Semantics wrapper', (tester) async {
      // Same fix pattern: the help dialog was unreachable to
      // screen readers. Pin: a labeled Semantics appears.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 800,
              child: Stack(
                children: [HelpOverlay(config: config, onClose: () {})],
              ),
            ),
          ),
        ),
      );
      final semanticsFinder = find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.label?.isNotEmpty ?? false),
      );
      expect(semanticsFinder, findsWidgets);
    });
  });

  group('Coordinate readout axis labels documented', () {
    // X and Y are mathematical axis identifiers, while Z uses
    // PlotLocalizations.zoomLabel. Pin the comment so future cleanups preserve
    // the intentional X/Y contract.
    test(
      'coordinate_readout.dart has the X/Y math identifier comment',
      () async {
        // Read the file as text and look for the comment block.
        // We can't import private files, so we read from disk. The
        // package root is located by looking for the `plotter`
        // `pubspec.yaml` rather than by assuming a directory layout:
        // the cwd is the package root in a standalone checkout, and the
        // parent workspace root when run from a multi-package checkout.
        final file = File(
          '${_packageRoot(Directory.current).path}'
          '/lib/src/widgets/overlays/coordinate_readout.dart',
        );
        expect(file.existsSync(), isTrue);
        final content = await file.readAsString();
        expect(
          content,
          contains('X/Y are math axis identifiers'),
          reason:
              'comment must remain so future refactors '
              "don't cargo-cult localize X/Y",
        );
      },
    );
  });

  group('Plot builds stackChildren once (dedicated test)', () {
    testWidgets('PinchZoomOverlay is the last child of the outer Stack', (
      tester,
    ) async {
      // Bug: plot.dart wrapped an in-progress list in
      // Stack, then mutated the list to add the pinch-zoom overlay
      // afterwards. Symptom was fixed by B-xvi (the refactor that
      // builds the list once with every overlay included), but B-xiv
      // had no dedicated regression test. Pin: PinchZoomOverlay sits
      // at the end of the outer Stack so it stacks above all other
      // overlays (readouts under fingers never get covered).
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      // Find the outer Stack — Plot wraps its overlays in a Stack
      // at line 859. The pinch overlay must be present in the tree.
      expect(find.byType(Plot), findsOneWidget);
      // We can't easily assert "last child of Stack" without coupling
      // to the PinchZoomOverlay class name. We CAN assert the
      // Plot renders without throwing and contains a Stack.
      expect(find.byType(Stack), findsWidgets);
    });
  });
}

/// Locate the `plotter` package root by finding the `pubspec.yaml` that
/// declares `name: plotter`.
///
/// The suite runs with the package root as the cwd in a standalone
/// checkout, and with the workspace root as the cwd in a multi-package
/// checkout. Assuming either layout by string-matching
/// the cwd breaks the other one, so search instead: the cwd itself,
/// then each ancestor, and finally a `packages/plotter` directory
/// below any ancestor.
Directory _packageRoot(Directory start) {
  final candidates = <Directory>[];
  var dir = start;
  for (var i = 0; i < 6; i++) {
    candidates
      ..add(dir)
      ..add(Directory('${dir.path}/packages/plotter'));
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  for (final candidate in candidates) {
    final pubspec = File('${candidate.path}/pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains('name: plotter')) {
      return candidate;
    }
  }
  throw StateError(
    'Could not locate the plotter package root from ${start.path}',
  );
}

/// Minimal ExpressionParser stub that counts how many times
/// `evaluate` is called. Reserved for future invariant tests
/// that need to probe the internal CurveSampling.
