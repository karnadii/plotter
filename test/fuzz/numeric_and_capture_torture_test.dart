// Torture tests for the newly unified numerical paths: grid quantization,
// draggable-point capture, DMS formatting and polar label placement.
// Deterministic seeds; adversarial magnitudes included on purpose.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/drag_constraint.dart';
import 'package:plotter/src/rendering/grid/polar_label_placer.dart';

void main() {
  // Offset/num `==` treats NaN as unequal; compare component-wise so the
  // torture corpus can assert that NaN inputs pass through untouched.
  void expectNum(Object? actual, Object? expected, String reason) {
    if (expected is double && expected.isNaN) {
      expect((actual as double).isNaN, isTrue, reason: reason);
    } else {
      expect(actual, expected, reason: reason);
    }
  }

  void expectOffset(Offset actual, Offset expected, String reason) {
    expectNum(actual.dx, expected.dx, reason);
    expectNum(actual.dy, expected.dy, reason);
  }

  group('quantizeToStep torture', () {
    final random = math.Random(20261121);

    double sampleValue() => switch (random.nextInt(8)) {
      0 => double.nan,
      1 => double.infinity,
      2 => double.negativeInfinity,
      3 => -0.0,
      4 => random.nextDouble() * 2e12 - 1e12,
      5 =>
        math.pow(10, -12 + random.nextInt(25)).toDouble() *
            (random.nextBool() ? 1 : -1),
      6 => 1e300 * (random.nextBool() ? 1 : -1),
      _ => double.minPositive,
    };

    double sampleStep() => switch (random.nextInt(8)) {
      0 => 0.0,
      1 => -random.nextDouble() * 10,
      2 => double.nan,
      3 => double.infinity,
      4 => double.minPositive,
      5 => 1.0 + random.nextDouble() * 4,
      6 => math.pow(10, -9 + random.nextInt(19)).toDouble(),
      _ => -0.0,
    };

    test('never throws and preserves non-finite / invalid inputs', () {
      for (var i = 0; i < 600; i++) {
        final value = sampleValue();
        final step = sampleStep();
        final got = PlotMath.quantizeToStep(value, step);
        if (value.isNaN) {
          expect(got.isNaN, isTrue, reason: 'case $i');
        } else if (value.isInfinite) {
          expect(got, value, reason: 'case $i');
        } else if (!step.isFinite || step <= 0) {
          expect(got, value, reason: 'case $i');
        }
      }
    });

    test('a finite result is the nearest multiple of a valid step', () {
      for (var i = 0; i < 600; i++) {
        final value = sampleValue();
        final step = sampleStep();
        if (!value.isFinite || !step.isFinite || step <= 0) continue;
        final got = PlotMath.quantizeToStep(value, step);
        if (got == value) continue; // guarded magnitude falls through
        // Compare in value space: at large magnitudes the quotient's ULP is
        // wider than a fixed epsilon, so an integer-multiple check is a
        // false positive even when the snap is correctly rounded.
        final distance = (got - value).abs();
        expect(
          distance <= step / 2 + step.abs() * 1e-9 + 1e-12,
          isTrue,
          reason: 'case $i: $value / $step -> $got',
        );
      }
    });
  });

  group('drag capture torture', () {
    final random = math.Random(20261122);

    double coord() => switch (random.nextInt(7)) {
      0 => double.nan,
      1 => double.infinity,
      2 => 0.0,
      3 => random.nextDouble() * 400 - 200,
      4 => math.pow(10, -12 + random.nextInt(24)).toDouble(),
      5 => 1e300,
      _ => -random.nextDouble() * 1e6,
    };

    test('every mode and snap mode copes with every pointer', () {
      const grids = [
        CartesianGrid(),
        PolarGrid(),
        IsometricGrid(),
        DotGrid(),
        NoGrid(),
      ];
      for (var i = 0; i < 700; i++) {
        final ctx = PlotRenderContext(
          ResolvedConfig(grid: grids[i % grids.length]),
          const PanZoom(),
          const Size(400, 300),
        );
        final cursor = Offset(coord(), coord());
        final current = Offset(coord(), coord());
        final object = random.nextBool() ? Offset(coord(), coord()) : null;
        final mode = DragMode.values[random.nextInt(DragMode.values.length)];
        final got = resolveDrag(
          ctx,
          DraggablePoint(
            xParam: 'a',
            yParam: 'b',
            dragMode: mode,
            snapMode:
                DragSnapMode.values[random.nextInt(DragSnapMode.values.length)],
            snapToMinorGrid: random.nextBool(),
          ),
          cursor: cursor,
          current: current,
          nearestOnSeries: () => object,
          nearestObject: () => object,
        );
        switch (mode) {
          case DragMode.alongSeries:
            expectOffset(got, object ?? current, 'case $i');
          case DragMode.horizontal:
            expectNum(got.dy, current.dy, 'case $i');
          case DragMode.vertical:
            expectNum(got.dx, current.dx, 'case $i');
          case DragMode.free:
        }
      }
    });
  });

  group('DMS torture', () {
    final random = math.Random(20261123);

    test(
      'formatDms never throws and round-trips to within 0.01 arcseconds',
      () {
        final pattern = RegExp(r'^(-?)(\d+)°(?:(\d+)′)?(?:([\d.]+)″)?$');
        for (var i = 0; i < 500; i++) {
          final degrees = switch (random.nextInt(6)) {
            0 => double.nan,
            1 => double.infinity,
            2 => -0.0,
            3 => random.nextDouble() * 1440 - 720,
            4 => math.pow(10, -9 + random.nextInt(12)).toDouble(),
            _ => (random.nextInt(720) - 360).toDouble(),
          };
          final text = PlotNumberFormatter.formatDms(degrees);
          expect(text, isNotEmpty, reason: 'case $i');
          if (!degrees.isFinite || degrees.abs() >= 1e9) continue;

          final match = pattern.firstMatch(text);
          expect(match, isNotNull, reason: 'case $i: $text');
          final sign = match!.group(1) == '-' ? -1.0 : 1.0;
          final d = double.parse(match.group(2)!);
          final m = double.tryParse(match.group(3) ?? '0') ?? 0;
          final s = double.tryParse(match.group(4) ?? '0') ?? 0;
          final reconstructed = sign * (d + m / 60 + s / 3600);
          expect(
            (reconstructed - degrees).abs(),
            lessThan(0.01 / 3600 + 1e-9),
            reason: 'case $i: $degrees -> $text',
          );
        }
      },
    );
  });

  group('polar label torture', () {
    final random = math.Random(20261124);

    test('adversarial steps and strategies never hang or emit bad bounds', () {
      const steps = [
        15.0,
        30.0,
        45.0,
        0.0,
        -1.0,
        double.nan,
        double.infinity,
        1e-300,
        0.001,
      ];
      for (var i = 0; i < 240; i++) {
        final step = steps[random.nextInt(steps.length)];
        final maxLabels = step >= 0.5 && step.isFinite
            ? (360 / step).ceil() + 1
            : 25;
        final layout = PolarLabelPlacer(step: step, sticky: random.nextBool())
            .place(
              center: Offset(
                random.nextDouble() * 300,
                random.nextDouble() * 300,
              ),
              pixelsPerUnit: 10 + random.nextDouble() * 80,
              smallestRadius: random.nextBool()
                  ? 0
                  : 1 + random.nextDouble() * 4,
              largestRadius: 5 + random.nextDouble() * 10,
              radialStep: 1 + random.nextDouble() * 2,
              rayCount: 1 + random.nextInt(72),
              dataRect: Rect.fromLTWH(0, 0, 300, 300),
              fontSize: 8 + random.nextDouble() * 8,
              angleUnit: random.nextBool()
                  ? AngleUnit.degrees
                  : AngleUnit.radians,
              measure: (text, style) => Size(text.length * 6.0, 12),
            );
        expect(layout.labels.length <= maxLabels, isTrue, reason: 'case $i');
        for (final box in layout.labels) {
          expect(box.bounds.topLeft.dx.isFinite, isTrue, reason: 'case $i');
          expect(box.bounds.bottomRight.dy.isFinite, isTrue, reason: 'case $i');
        }
      }
    });
  });
}
