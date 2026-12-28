// Step strategies, opacity layers and label-area bookkeeping.
// These tests intentionally use only the public `package:plotter` barrel.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('NiceStepResolver', () {
    test('decimal ladder resolves the smallest nice step >= target', () {
      final resolver = LadderNiceStepResolver.decimal;
      expect(resolver.resolve(1).major, 1);
      final stepped = resolver.resolve(1.1);
      expect(stepped.major, 2);
      expect(stepped.minor, 0.5);
      expect(resolver.resolve(6).major, 10);
    });

    test('pi and custom ladders are available', () {
      final piStep = LadderNiceStepResolver.pi.resolve(3.2);
      expect(piStep.major, closeTo(2 * math.pi, 1e-9));
      expect(piStep.minor, closeTo(2 * math.pi / 4, 1e-9));

      const quarters = LadderNiceStepResolver(
        StepLadder(base: 10, major: [0.25, 0.5, 1.25], minor: [4, 4, 5]),
      );
      expect(quarters.resolve(0.3).major, 0.5);
    });

    test('malformed ladders are fail-soft', () {
      final malformed = StepLadder(
        base: 10,
        major: [1, 2],
        minor: [5], // deliberately shorter and zero divisor below
      );
      final resolver = LadderNiceStepResolver(malformed);
      expect(resolver.resolve(2.1).major, 10);
      final zeroDivisor = LadderNiceStepResolver(
        StepLadder(base: 10, major: [1], minor: [0]),
      );
      final fallback = zeroDivisor.resolve(2);
      expect(fallback.major, 1);
      expect(fallback.minor, 0.2);
    });

    test('non-finite and non-positive targets are fail-soft', () {
      for (final value in <double>[double.nan, double.infinity, 0, -1]) {
        final step = LadderNiceStepResolver.decimal.resolve(value);
        expect(step.major, 1);
        expect(step.minor, 0.2);
      }
    });
  });

  group('OpacityLayers', () {
    test('standard values composite a major line over a minor line', () {
      expect(OpacityLayers.standard.compositeMajorAlpha, closeTo(0.2, 1e-4));
      expect(OpacityLayers.opaque.compositeMajorAlpha, 1);
      expect(
        OpacityLayers.standard.copyWith(axis: 0.5),
        const OpacityLayers(
          axis: 0.5,
          major: 0.68,
          minor: 0.60,
          subMinor: 0.52,
        ),
      );
    });
  });

  group('Cardinality guards', () {
    test('step ladder lists stay aligned', () {
      expect(StepLadder.decimal.major.length, StepLadder.decimal.minor.length);
      expect(StepLadder.pi.major.length, StepLadder.pi.minor.length);
      expect(
        StepLadder.piOverThree.major.length,
        StepLadder.piOverThree.minor.length,
      );
    });
  });
}
