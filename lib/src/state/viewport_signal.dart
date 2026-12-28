import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../rendering/pan_zoom.dart';

/// Creates the notifier that backs a [ViewportManager] / `PlotController`.
@internal
ValueNotifier<PanZoom> createViewportNotifier([
  PanZoom initial = const PanZoom(),
]) => DeferredNotifyValueNotifier<PanZoom>(initial);

/// A [ValueNotifier] that commits a value immediately but can defer firing
/// its listeners until after the current frame.
///
/// Flutter forbids marking an element outside the current build target dirty
/// while building. A host listener that mirrors the viewport into a
/// `TextEditingController` therefore throws when the library publishes a
/// viewport change from `PlotState.didUpdateWidget`. Deferring the *value*
/// would be wrong — same-build reads (sampling, undo-history seeding,
/// post-clamp checks) need it — so only the notification is deferred.
@internal
class DeferredNotifyValueNotifier<T> extends ValueNotifier<T> {
  /// Creates a notifier seeded with [value].
  DeferredNotifyValueNotifier(super.value);

  bool _withholding = false;
  bool _notificationPending = false;
  bool _disposed = false;

  /// Assigns [newValue] now; notifies listeners now unless
  /// [deferNotification] is set, in which case notification runs post-frame.
  /// `value` reflects [newValue] immediately either way.
  void publish(T newValue, {required bool deferNotification}) {
    if (_disposed || newValue == value) return;
    if (!deferNotification) {
      value = newValue;
      return;
    }
    final alreadyPending = _notificationPending;
    _withholding = true;
    try {
      value = newValue; // notifies, but the override below swallows it
    } finally {
      _withholding = false;
    }
    if (alreadyPending) return;
    _notificationPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notificationPending = false;
      if (_disposed) return;
      // ignore: invalid_use_of_visible_for_testing_member
      super.notifyListeners();
    });
  }

  @override
  void notifyListeners() {
    if (_withholding) {
      _notificationPending = true;
      return;
    }
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Whether a viewport write is happening in the build/layout/paint phase.
@internal
bool get isInFramePipelinePhase =>
    SchedulerBinding.instance.schedulerPhase ==
    SchedulerPhase.persistentCallbacks;
