import 'view_position.dart';

/// Bounded undo/redo history of [ViewPosition] snapshots.
///
/// The plot pushes a snapshot on every meaningful user gesture
/// (pan/zoom end, R-reset, double-tap reset). [undo] pops the
/// current snapshot into the redo stack and returns the prior
/// snapshot; [redo] does the reverse. Any new [record] call clears
/// the redo stack — the standard editor semantics.
///
/// History is bounded to [maxSize] entries (default 50). When the
/// stack overflows, the oldest entry is dropped.
final class ViewHistory {
  /// Maximum number of states retained. Older entries are evicted
  /// when a new [record] would exceed the bound.
  static const int maxSize = 50;

  final List<ViewPosition> _stack = [];
  final List<ViewPosition> _redo = [];

  /// Records [state] as the new current state. No-op when [state]
  /// equals the most recent entry (avoids spamming history with
  /// identical frames). Clears the redo stack either way — a
  /// duplicate record must not resurrect stale redo entries
  /// that no longer correspond to the current history.
  void record(ViewPosition state) {
    // Always clear the redo stack first, before any early-return.
    // If we cleared only on the add path, a duplicate record
    // (state == _stack.last) would short-circuit and leave the
    // redo stack holding entries from a branch the user can no
    // longer reach.
    _redo.clear();
    if (_stack.isNotEmpty && _stack.last == state) return;
    _stack.add(state);
    if (_stack.length > maxSize) _stack.removeAt(0);
  }

  /// True when [undo] would return a non-null state — i.e. the
  /// stack has at least two entries (the current and one prior).
  bool get canUndo => _stack.length >= 2;

  /// True when [redo] would return a non-null state.
  bool get canRedo => _redo.isNotEmpty;

  /// Pops the most recent state into the redo stack and returns
  /// the new current state. Returns `null` if there is nothing
  /// to undo.
  ViewPosition? undo() {
    if (!canUndo) return null;
    _redo.add(_stack.removeLast());
    return _stack.last;
  }

  /// Pops a state from the redo stack and returns it (also
  /// recorded as the new current). Returns `null` if there is
  /// nothing to redo.
  ///
  /// The redo stack is bounded to [maxSize] entries to mirror
  /// [record]'s cap on the undo stack — without this, a long
  /// back-and-forth session can accumulate unbounded redo
  /// entries and leak memory.
  ViewPosition? redo() {
    if (!canRedo) return null;
    final next = _redo.removeLast();
    _stack.add(next);
    if (_stack.length > maxSize) _stack.removeAt(0);
    return next;
  }

  /// Drops both stacks. Used when the plot is reconfigured with a
  /// new viewport (the prior history refers to the old bounds).
  void clear() {
    _stack.clear();
    _redo.clear();
  }

  /// Number of states in the undo stack.
  int get length => _stack.length;

  /// Number of states in the redo stack.
  int get redoLength => _redo.length;

  /// The most recent recorded state, or `null` if empty.
  ViewPosition? get current => _stack.isEmpty ? null : _stack.last;
}
