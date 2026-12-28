// Tests for ParameterAnimation widget.
//
// Verifies the binding contract: the widget reads from an
// externally-owned Animation<double>, converts it into per-parameter
// numeric values for an [PlotParameters] payload, and rebuilds the
// builder output on each tick where a value changed. Plotter does
// NOT own the AnimationController — that stays in the host.
//
// First-frame semantics: each parameter starts at
// `AnimatedParameter.initial`, or else where the animation is, so that
// the first tick does not jump.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('ParameterAnimation', () {
    testWidgets('emits initial values at first build', (tester) async {
      PlotParameters? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: ParameterAnimation(
            animation: const AlwaysStoppedAnimation<double>(0.0),
            parameters: const [
              AnimatedParameter(name: 'a', min: 0, max: 10),
              AnimatedParameter(name: 'b', min: 1, max: 5, initial: 3),
            ],
            builder: (params) {
              captured = params;
              return const SizedBox();
            },
          ),
        ),
      );

      // AlwaysStoppedAnimation never notifies, so the values stay.
      final params = captured!;
      expect(params['a'], 0.0); // where the animation is
      expect(params['b'], 3.0); // explicit initial
    });

    testWidgets('starts where the animation is', (tester) async {
      PlotParameters? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: ParameterAnimation(
            animation: const AlwaysStoppedAnimation<double>(0.3),
            parameters: const [AnimatedParameter(name: 'a', min: 0, max: 10)],
            builder: (params) {
              captured = params;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(captured!['a'], 3.0);
    });

    testWidgets('AnimationController tick updates builder output', (
      tester,
    ) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 1),
      );
      addTearDown(controller.dispose);

      var buildCount = 0;
      late PlotParameters lastParams;
      await tester.pumpWidget(
        MaterialApp(
          home: ParameterAnimation(
            animation: controller,
            parameters: const [AnimatedParameter(name: 'a', min: 0, max: 10)],
            builder: (params) {
              buildCount++;
              lastParams = params;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(buildCount, 1);
      expect(lastParams['a'], 0.0);

      // Tick to 1.0 (single step). The AnimationController
      // notifyListeners path is identical to what a Ticker-driven
      // tick produces, so this exercises the same code path.
      controller.value = 1.0;
      // ignore: invalid_use_of_protected_member
      controller.notifyListeners();
      await tester.pump();
      expect(buildCount, 2);
      expect(lastParams['a'], 10.0);

      // Tick back to 0.
      controller.value = 0.0;
      // ignore: invalid_use_of_protected_member
      controller.notifyListeners();
      await tester.pump();
      expect(buildCount, 3);
      expect(lastParams['a'], 0.0);
    });

    testWidgets('does not rebuild when animation value is unchanged', (
      tester,
    ) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 1),
      );
      addTearDown(controller.dispose);

      var buildCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ParameterAnimation(
            animation: controller,
            parameters: const [AnimatedParameter(name: 'a', min: 0, max: 10)],
            builder: (_) {
              buildCount++;
              return const SizedBox();
            },
          ),
        ),
      );

      final initialCount = buildCount;
      // Pump without changing controller.value → no listener fire,
      // no rebuild.
      await tester.pump();
      expect(buildCount, initialCount);
    });

    testWidgets('phase offset staggers parameters correctly', (tester) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 1),
      );
      addTearDown(controller.dispose);

      late PlotParameters params;
      await tester.pumpWidget(
        MaterialApp(
          home: ParameterAnimation(
            animation: controller,
            parameters: const [
              AnimatedParameter(name: 'a', min: 0, max: 10, phaseOffset: 0.0),
              AnimatedParameter(name: 'b', min: 0, max: 10, phaseOffset: 0.5),
            ],
            builder: (p) {
              params = p;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(params['a'], 0.0);
      expect(params['b'], 5.0);

      // Drive the controller to 0.25. After settle, listener
      // has fired multiple times; final values reflect t=0.25.
      // a shifts by 0.25 → 2.5; b shifts by 0.75 → 7.5.
      controller.value = 0.25;
      // Tickle the listener manually since direct .value= doesn't
      // fire listeners reliably across all test paths. The
      // AnimationController subclass does notify on direct value
      // assignment, but explicit notification is unambiguous.
      // ignore: invalid_use_of_protected_member
      controller.notifyListeners();
      await tester.pump();
      expect(params['a'], closeTo(2.5, 0.01));
      expect(params['b'], closeTo(7.5, 0.01));
    });

    testWidgets('wraps phase around modulo 1.0', (tester) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 1),
      );
      addTearDown(controller.dispose);

      late PlotParameters params;
      await tester.pumpWidget(
        MaterialApp(
          home: ParameterAnimation(
            animation: controller,
            parameters: const [
              AnimatedParameter(name: 'a', min: 0, max: 10, phaseOffset: 0.9),
            ],
            builder: (p) {
              params = p;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(params['a'], closeTo(9, 1e-9));

      // At t=0.3, shifted = (0.3 + 0.9) % 1.0 ≈ 0.2 → 2. Float
      // precision means 0.3 + 0.9 = 1.2000000000000002, so we
      // use closeTo instead of ==.
      controller.value = 0.3;
      // ignore: invalid_use_of_protected_member
      controller.notifyListeners();
      await tester.pump();
      expect(params['a'], closeTo(2.0, 1e-9));

      // At t=0.5, shifted = (0.5 + 0.9) % 1.0 ≈ 0.4 → 4.
      controller.value = 0.5;
      // ignore: invalid_use_of_protected_member
      controller.notifyListeners();
      await tester.pump();
      expect(params['a'], closeTo(4.0, 1e-9));

      // At t=0.95, shifted = (0.95 + 0.9) % 1.0 ≈ 0.85 → 8.5.
      controller.value = 0.95;
      // ignore: invalid_use_of_protected_member
      controller.notifyListeners();
      await tester.pump();
      expect(params['a'], closeTo(8.5, 0.01));
    });

    testWidgets('switches animation source on didUpdateWidget', (tester) async {
      final c1 = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 1),
      );
      final c2 = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 1),
      );
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);

      late PlotParameters params;
      Widget build(Animation<double> a) {
        return ParameterAnimation(
          animation: a,
          parameters: const [AnimatedParameter(name: 'a', min: 0, max: 10)],
          builder: (p) {
            params = p;
            return const SizedBox();
          },
        );
      }

      await tester.pumpWidget(MaterialApp(home: build(c1)));
      expect(params['a'], 0.0);

      // Drive c1 to 0.5.
      c1.value = 0.5;
      // ignore: invalid_use_of_protected_member
      c1.notifyListeners();
      await tester.pump();
      expect(params['a'], 5.0);

      // The other one stands at its start.
      await tester.pumpWidget(MaterialApp(home: build(c2)));
      expect(params['a'], 0.0);

      // Drive c2 to 0.8 — listener fires, value updates to 8.
      c2.value = 0.8;
      // ignore: invalid_use_of_protected_member
      c2.notifyListeners();
      await tester.pump();
      expect(params['a'], closeTo(8.0, 0.01));

      // c1 changes no longer affect us.
      c1.value = 0.0;
      // ignore: invalid_use_of_protected_member
      c1.notifyListeners();
      await tester.pump();
      expect(params['a'], closeTo(8.0, 0.01));

      // c2 changes still do.
      c2.value = 0.2;
      // ignore: invalid_use_of_protected_member
      c2.notifyListeners();
      await tester.pump();
      expect(params['a'], closeTo(2.0, 0.01));
    });

    testWidgets('rebuilds on parameter list change', (tester) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 1),
      );
      addTearDown(controller.dispose);

      var lastSeenParams = PlotParameters.empty;
      Widget build(List<AnimatedParameter> ps) {
        return ParameterAnimation(
          animation: controller,
          parameters: ps,
          builder: (p) {
            lastSeenParams = p;
            return const SizedBox();
          },
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          home: build(const [AnimatedParameter(name: 'a', min: 0, max: 10)]),
        ),
      );
      expect(lastSeenParams['a'], 0.0);
      expect(lastSeenParams['b'], isNull);

      // Swap to a two-parameter list; `b` has explicit initial=7.
      await tester.pumpWidget(
        MaterialApp(
          home: build(const [
            AnimatedParameter(name: 'a', min: 0, max: 10),
            AnimatedParameter(name: 'b', min: 0, max: 20, initial: 7),
          ]),
        ),
      );
      expect(lastSeenParams['a'], 0.0);
      expect(lastSeenParams['b'], 7.0);
    });

    testWidgets('empty parameter list yields empty PlotParameters', (
      tester,
    ) async {
      PlotParameters? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: ParameterAnimation(
            animation: const AlwaysStoppedAnimation<double>(0.0),
            parameters: const [],
            builder: (params) {
              captured = params;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(captured, isNotNull);
      final emptyParams = captured!;
      expect(emptyParams.isEmpty, isTrue);
    });

    testWidgets(
      'disposes without disposing the externally-owned animation source',
      (tester) async {
        final controller = AnimationController(
          vsync: const TestVSync(),
          duration: const Duration(seconds: 1),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ParameterAnimation(
              animation: controller,
              parameters: const [AnimatedParameter(name: 'a', min: 0, max: 10)],
              builder: (_) => const SizedBox(),
            ),
          ),
        );

        // Replace with a non-animation subtree. The widget is gone
        // but controller is still owned by us.
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));

        // The animation source must still be usable after the
        // widget is gone — that's the proof that ParameterAnimation
        // does not own it.
        controller.value = 0.7;
        controller.dispose();
      },
    );
  });

  group('AnimatedParameter', () {
    testWidgets('goes back with reverse, and never jumps', (tester) async {
      final controller = AnimationController(
        vsync: tester,
        duration: const Duration(seconds: 1),
      );
      addTearDown(controller.dispose);
      final values = <double>[];
      await tester.pumpWidget(
        ParameterAnimation(
          animation: controller,
          parameters: const [
            AnimatedParameter(
              name: 'a',
              min: 0,
              max: 10,
              reverse: true,
              phaseOffset: 0.25,
            ),
          ],
          builder: (parameters) {
            values.add(parameters['a']!);
            return const SizedBox();
          },
        ),
      );
      controller.repeat();
      for (var i = 0; i < 41; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      controller.stop();
      expect(values.first, 5);
      expect(values, contains(closeTo(10, 1e-9)));
      expect(values, contains(closeTo(0, 1e-9)));
      for (var i = 1; i < values.length; i++) {
        expect((values[i] - values[i - 1]).abs(), lessThan(1.0001));
      }
    });

    test('asserts min < max', () {
      expect(
        () => AnimatedParameter(name: 'a', min: 10, max: 5),
        throwsAssertionError,
      );
    });

    test('Equatable compares all fields', () {
      const a = AnimatedParameter(name: 'a', min: 0, max: 1, phaseOffset: 0.25);
      const b = AnimatedParameter(name: 'a', min: 0, max: 1, phaseOffset: 0.25);
      const c = AnimatedParameter(name: 'a', min: 0, max: 2, phaseOffset: 0.25);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('asserts phaseOffset in [0, 1)', () {
      expect(
        () => AnimatedParameter(name: 'a', min: 0, max: 1, phaseOffset: 1.0),
        throwsAssertionError,
      );
      expect(
        () => AnimatedParameter(name: 'a', min: 0, max: 1, phaseOffset: -0.1),
        throwsAssertionError,
      );
    });

    test('accepts boundary phaseOffset values', () {
      AnimatedParameter(name: 'a', min: 0, max: 1, phaseOffset: 0.0);
      AnimatedParameter(name: 'a', min: 0, max: 1, phaseOffset: 0.999);
    });
  });
}
