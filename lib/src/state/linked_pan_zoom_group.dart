import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'plot_controller.dart';
import '../rendering/pan_zoom.dart';

/// Synchronizes pan/zoom across a set of plots — e.g. the locked X-axis
/// workflow for stacked views of `f`, `f'` and `f''`.
///
/// Each registered plot is observed through [PlotSignals.panZoom]. When
/// one plot's viewport changes, the selected components ([linkZoom],
/// [linkPanX], [linkPanY]) are copied to every other member. Re-entrant
/// notifications are suppressed, so a group of any size settles in one pass.
///
/// Plots keep their own [ViewportSpec]/config; only the shared components of
/// the dynamic [PanZoom] are propagated. Call [dispose] when the
/// owning widget goes away to detach every listener.
class LinkedPanZoomGroup {
  /// Creates a group with the given components linked.
  ///
  /// Defaults mirror the common stacked-view case: shared X pan and zoom,
  /// independent Y pan (linkPanY defaults to `false`).
  LinkedPanZoomGroup({
    this.linkZoom = true,
    this.linkPanX = true,
    this.linkPanY = false,
  });

  /// Whether [PanZoom.zoom] is shared.
  final bool linkZoom;

  /// Whether [PanZoom.panX] is shared.
  final bool linkPanX;

  /// Whether [PanZoom.panY] is shared.
  final bool linkPanY;

  final HashMap<PlotController, VoidCallback> _listeners =
      HashMap<PlotController, VoidCallback>.identity();
  bool _propagating = false;
  bool _disposed = false;

  /// The plots currently synchronized by this group (insertion order is not
  /// guaranteed; membership is by identity).
  Iterable<PlotController> get members => _listeners.keys;

  /// Registers [plot]. Re-registering the same instance is a no-op.
  ///
  /// Throws a [StateError] after [dispose], since a disposed group cannot
  /// own new listeners safely.
  void add(PlotController plot) {
    if (_disposed) {
      throw StateError('LinkedPanZoomGroup.dispose() already called');
    }
    if (_listeners.containsKey(plot)) return;
    void listener() => _onChanged(plot);
    _listeners[plot] = listener;
    plot.signals.panZoom.addListener(listener);
  }

  /// Unregisters [plot]. Not an error when [plot] was never registered.
  void remove(PlotController plot) {
    final listener = _listeners.remove(plot);
    if (listener != null) plot.signals.panZoom.removeListener(listener);
  }

  /// Detaches every listener. Idempotent; the group cannot be reused
  /// afterwards.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final entry in _listeners.entries) {
      entry.key.signals.panZoom.removeListener(entry.value);
    }
    _listeners.clear();
  }

  void _onChanged(PlotController source) {
    if (_propagating || _disposed) return;
    final next = source.panZoom;
    _propagating = true;
    try {
      for (final plot in _listeners.keys) {
        if (identical(plot, source) || !plot.isAttached) continue;
        final current = plot.panZoom;
        final target = PanZoom(
          zoom: linkZoom ? next.zoom : current.zoom,
          panX: linkPanX ? next.panX : current.panX,
          panY: linkPanY ? next.panY : current.panY,
        );
        if (target == current) continue;
        plot.mutatePanZoom((_) => target);
      }
    } finally {
      _propagating = false;
    }
  }
}
