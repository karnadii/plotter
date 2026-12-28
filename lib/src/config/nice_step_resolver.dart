import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// A "nice number" ladder: a numeric [base], [major] mantissas and a [minor]
/// divisor for each major entry.
///
/// The standard decimal ladder uses `base: 10`, `major: [1, 2, 5]`, and
/// `minor: [5, 4, 5]`.
@immutable
final class StepLadder extends Equatable {
  /// Creates a ladder. [minor] must have the same length as [major].
  // `major` and `minor` are expected to have the same length; this cannot be
  // asserted in a const constructor because `List.length` is not a const
  // expression. Resolvers guard against mismatched lengths at resolution.
  const StepLadder({
    required this.base,
    required this.major,
    required this.minor,
  });

  /// Numeric base of the exponent ladder (10 for decimal and π ladders).
  final double base;

  /// Major mantissas, e.g. `[1, 2, 5]`.
  final List<double> major;

  /// Minor divisors corresponding 1:1 with [major], e.g. `[5, 4, 5]`.
  final List<int> minor;

  /// Decimal 1/2/5 × 10ⁿ with minor divisors 5/4/5.
  static const decimal = StepLadder(
    base: 10,
    major: [1, 2, 5],
    minor: [5, 4, 5],
  );

  /// π, 2π, 5π per decade with minor divisors 4/4/5.
  static const pi = StepLadder(
    base: 10,
    major: [_pi, 2 * _pi, 5 * _pi],
    minor: [4, 4, 5],
  );

  /// π/3 on a base-2 ladder with minor divisor 3.
  static const piOverThree = StepLadder(base: 2, major: [_pi / 3], minor: [3]);

  static const double _pi = 3.141592653589793;

  @override
  List<Object?> get props => [base, major, minor];
}

/// The result of resolving a target step: a [major] step and its [minor] step.
@immutable
final class ResolvedStep extends Equatable {
  /// Creates a resolved step pair.
  const ResolvedStep({required this.major, required this.minor});

  /// The chosen major step in world units.
  final double major;

  /// The chosen minor step in world units.
  final double minor;

  @override
  List<Object?> get props => [major, minor];
}

/// Strategy for turning a desired world-space step into a "nice" step pair.
///
/// Implementations must be fail-soft: non-finite or non-positive input returns
/// a safe fallback rather than throwing during a paint frame.
abstract class NiceStepResolver extends Equatable {
  /// Creates a resolver.
  const NiceStepResolver();

  /// Returns the smallest nice step greater than or equal to
  /// [targetWorldStep], together with its minor step.
  ResolvedStep resolve(double targetWorldStep);
}

/// Ladder-based resolver computing nice steps as:
///
/// `u = ceil(log(target / c) / log(base)); candidate = c · base^u`;
/// the smallest candidate across all ladder entries wins.
final class LadderNiceStepResolver extends NiceStepResolver {
  /// Creates a resolver for [ladder].
  const LadderNiceStepResolver(this.ladder);

  /// The ladder used for resolution.
  final StepLadder ladder;

  /// The default decimal resolver.
  static const decimal = LadderNiceStepResolver(StepLadder.decimal);

  /// The π resolver.
  static const pi = LadderNiceStepResolver(StepLadder.pi);

  /// The π/3 resolver.
  static const piOverThree = LadderNiceStepResolver(StepLadder.piOverThree);

  @override
  ResolvedStep resolve(double targetWorldStep) {
    if (!targetWorldStep.isFinite || targetWorldStep <= 0) {
      return const ResolvedStep(major: 1, minor: 0.2);
    }
    final logBase = math.log(ladder.base);
    if (logBase <= 0 || !logBase.isFinite) {
      return const ResolvedStep(major: 1, minor: 0.2);
    }

    var bestMajor = double.infinity;
    var bestMinor = double.infinity;
    for (var i = 0; i < ladder.major.length; i++) {
      // A caller-supplied ladder may be malformed. Skip unusable entries
      // instead of throwing from a paint frame (fail-soft).
      if (i >= ladder.minor.length) continue;
      final mantissa = ladder.major[i];
      final divisor = ladder.minor[i];
      if (mantissa <= 0 || !mantissa.isFinite || divisor <= 0) continue;
      final exponent = (math.log(targetWorldStep / mantissa) / logBase).ceil();
      final candidate = mantissa * math.pow(ladder.base, exponent).toDouble();
      if (candidate.isFinite && candidate > 0 && candidate < bestMajor) {
        bestMajor = candidate;
        bestMinor = candidate / divisor;
      }
    }
    if (!bestMajor.isFinite || bestMajor <= 0) {
      return const ResolvedStep(major: 1, minor: 0.2);
    }
    return ResolvedStep(major: bestMajor, minor: bestMinor);
  }

  @override
  List<Object?> get props => [ladder];
}
