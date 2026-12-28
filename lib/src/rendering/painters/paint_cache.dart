// Shared Paint instances for the hot chrome paint paths.
//
// Flutter paints at 60-120 Hz; constructing a Paint (and a new Color) inside
// a paint method is pure garbage on every frame. This cache hands out one
// instance per logical role and exposes a debug counter so tests can prove
// that steady-state frames allocate zero new Paint objects.
import 'dart:ui';

/// Process-wide cache of reusable [Paint] objects for chrome painters.
///
/// Paints are keyed by a stable logical role (for example `crosshair.line`).
/// Callers must configure mutable fields (colour, stroke width) on every use
/// because instances are shared between frames and between plots. The cache
/// is safe on Flutter's single-threaded UI isolate.
class PaintCache {
  PaintCache._();

  /// The single shared cache instance.
  static final PaintCache instance = PaintCache._();

  final Map<String, Paint> _paints = <String, Paint>{};
  final Map<String, Path> _paths = <String, Path>{};

  int _allocationCount = 0;

  /// Number of [Paint] objects created since the last counter reset.
  ///
  /// Intended for allocation guards: reset before a warm-up paint, then
  /// assert this stays at zero across a burst of steady-state frames.
  int get debugAllocationCount => _allocationCount;

  /// Resets the debug allocation counter to zero.
  void resetDebugCounter() => _allocationCount = 0;

  /// Returns the cached paint for [key], creating it once via [builder].
  Paint get(String key, Paint Function() builder) {
    final existing = _paints[key];
    if (existing != null) return existing;
    final created = builder();
    _paints[key] = created;
    _allocationCount++;
    return created;
  }

  /// Returns the cached path for [key], creating it once via [builder].
  ///
  /// Callers must call [Path.reset] before reusing it for new geometry.
  Path path(String key, Path Function() builder) {
    final existing = _paths[key];
    if (existing != null) return existing;
    final created = builder();
    _paths[key] = created;
    _allocationCount++;
    return created;
  }
}
