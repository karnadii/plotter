/// Throwing validators shared by series constructors.
///
/// Unlike [guards](guards.dart) — non-throwing boolean predicates for the
/// paint and sampling hot paths — these helpers throw [ArgumentError] so
/// programmer errors surface at construction time in every build mode
/// (asserts are stripped from release builds and cannot be relied on).
library;

/// Throws [ArgumentError] when [value] is NaN or infinite.
void requireFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be finite');
  }
}

/// Throws [ArgumentError] when [value] is not finite and strictly positive.
///
/// Accepts [num] so integer knobs (e.g. grid densities) share the same
/// contract as double knobs; integers are always finite, so only the
/// positivity check applies to them.
void requirePositive(num value, String name) {
  if (value is double && !value.isFinite) {
    throw ArgumentError.value(value, name, 'must be finite and positive');
  }
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be finite and positive');
  }
}

/// Throws [ArgumentError] when [value] falls outside the closed unit
/// interval `[0.0, 1.0]` (opacities, alpha multipliers).
///
/// Accepts [num] so integer `0`/`1` pass without a `.toDouble()` at the
/// call site; NaN and infinities are rejected.
void requireRange01(num value, String name) {
  final inRange = value >= 0 && value <= 1;
  final finite = value is int || (value is double && value.isFinite);
  if (!finite || !inRange) {
    throw ArgumentError.value(value, name, 'must be in [0.0, 1.0]');
  }
}

/// Validates an optional per-axis grid-resolution override.
///
/// Returns `null` unchanged (the caller keeps its pixel-derived grid) and
/// returns any in-range value unchanged. Throws [ArgumentError] when the
/// override falls outside `[min, max]` — a typo'd override must surface,
/// not silently reshape the sampling grid.
int? validateGridResolution(
  int? resolution, {
  int min = 10,
  int max = 600,
  String name = 'resolution',
}) {
  if (resolution == null) return null;
  if (resolution < min || resolution > max) {
    throw ArgumentError.value(
      resolution,
      name,
      'must be in [$min, $max] when set',
    );
  }
  return resolution;
}
