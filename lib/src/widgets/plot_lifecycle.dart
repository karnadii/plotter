import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../state/interaction_handler.dart';
import '../rendering/pan_zoom.dart';
import '../series/plot_series.dart';

/// Stop callback for a plot-internal listener registered against a
/// [ValueListenable]. Calling the returned function removes the
/// listener and stops any further notifications.
typedef EffectStop = void Function();

/// Owns the long-lived side-state of a [Plot] widget that is independent
/// of the build config: keyboard focus, the series-highlight animation
/// ticker, the two notifier-based effects (selection dim and viewport
/// change callback), and the `seriesHighlightValue` notifier that
/// drives the non-selected alpha.
///
/// Extracted from `_PlotState` so the widget body can stay focused on
/// building the widget tree. The mixin is applied to a `State` that
/// also mixes in `TickerProvider` (e.g. `TickerProviderStateMixin`).
mixin PlotLifecycle<T extends StatefulWidget> on State<T>, TickerProvider {
  final FocusNode _focusNode = FocusNode();
  final ValueNotifier<double> _seriesHighlightValue = ValueNotifier(0.0);
  // A single long-lived Ticker drives the highlight animation. Reusing
  // one Ticker (vs. creating per call) avoids per-tick TickerProvider
  // bookkeeping and lets us cancel an in-flight animation cleanly by
  // resetting the target start time on the next request.
  Ticker? _highlightTicker;
  double _highlightFrom = 0.0;
  double _highlightTo = 0.0;

  // Nullable so dispose() is safe even if initState() throws partway
  // through and the effect hasn't been registered yet.
  EffectStop? _selectionEffectStop;

  /// The focus node used by the plot's keyboard event handling.
  FocusNode get focusNode => _focusNode;

  final _isReachedByKey = ValueNotifier<bool>(false);

  /// Whether the keyboard brought the focus to the plot. A click does not, as
  /// whoever clicks sees where that was.
  ValueListenable<bool> get isReachedByKey => _isReachedByKey;

  void _onFocusChanged() {
    final hasFocus = _focusNode.hasPrimaryFocus;
    if (hasFocus && _isReachedByKey.value) return;
    _isReachedByKey.value =
        hasFocus && HardwareKeyboard.instance.logicalKeysPressed.isNotEmpty;
  }

  /// The series-highlight tween value (0..1). 0 = no selection, 1 =
  /// selection fully applied. The static painter subscribes to this
  /// signal so each tween frame triggers a repaint with the
  /// interpolated `nonSelectedAlpha`; without this, the first tap
  /// only shows the dim after a cursor move forces a rebuild.
  ValueListenable<double> get seriesHighlightValueSignal =>
      _seriesHighlightValue;

  /// Subclass contract: the interaction handler whose selectedSeries
  /// notifier drives the highlight animation.
  InteractionHandler get interactionHandler;

  /// Subclass contract: the pan/zoom notifier. Dropped the
  /// widget-level `onViewportChanged` callback — callers subscribe to
  /// this signal directly via [PlotController.panZoomSignal].
  ValueListenable<PanZoom> get panZoomSignal;

  /// Sets up the selection-highlight listener. Call once from
  /// `initState()` after the interaction handler is constructed.
  ///
  /// The selection listener reads `interactionHandler.selectedSeriesSignal`
  /// and drives a 0..1 tween (`_seriesHighlightValue`) that the
  /// `nonSelectedAlpha` getter interpolates against. Toggling the same
  /// series on and off (e.g. via `toggleSeries`) makes the tween reverse
  /// from its current position rather than snapping, because the
  /// `from` value passed to `_animateHighlight` is always the live
  /// notifier value, not 0/1.
  void initPlotLifecycle() {
    _focusNode
      ..removeListener(_onFocusChanged)
      ..addListener(_onFocusChanged);
    _lifecycleHandler = interactionHandler;
    // Capture the instance: reading the `_lifecycleHandler` field
    // inside the stop closure would unbind from the NEW handler
    // after a controller swap (reinit), leaking the old
    // subscription. See `reinitPlotLifecycle`.
    final handler = _lifecycleHandler!;
    handler.selectedSeriesSignal.addListener(_onLifecycleSelectionChanged);
    _selectionEffectStop = () => handler.selectedSeriesSignal.removeListener(
      _onLifecycleSelectionChanged,
    );
    // Run the body once on registration so the highlight tween
    // state matches the live selection even when the listener
    // never fires (e.g. first paint after a theme switch where
    // selectedSeriesSignal retained its previous value).
    _onLifecycleSelectionChanged();
  }

  /// Re-binds the highlight listener after the interaction handler is
  /// replaced (controller swap). The handler is captured explicitly so
  /// the old listener is removed from the OLD handler — removing via
  /// the `interactionHandler` getter after the swap would target the
  /// new handler (never added) and leak the old subscription.
  void reinitPlotLifecycle() {
    _selectionEffectStop?.call();
    _selectionEffectStop = null;
    initPlotLifecycle();
  }

  InteractionHandler? _lifecycleHandler;

  /// The last selected series, for as long as the others are still dimmed.
  List<PlotSeries> _lastSelected = const [];

  /// The series that stand out from the others: the selected ones, or those that
  /// were until now while the others come back.
  List<PlotSeries> get highlightedSeries {
    final selected = interactionHandler.selectedSeries;
    return selected.isEmpty && _seriesHighlightValue.value > 0
        ? _lastSelected
        : selected;
  }

  void _onLifecycleSelectionChanged() {
    final selected = interactionHandler.selectedSeries;
    if (selected.isNotEmpty) _lastSelected = selected;
    if (selected.isNotEmpty && _seriesHighlightValue.value != 1.0) {
      _animateHighlight(_seriesHighlightValue.value, 1.0);
    } else if (selected.isEmpty && _seriesHighlightValue.value != 0.0) {
      _animateHighlight(_seriesHighlightValue.value, 0.0);
    }
  }

  /// Toggles the focus node. The first-pointer-down behavior is
  /// implemented at the widget level (the `Listener` calls this);
  /// the guard here makes the call idempotent.
  void requestKeyboardFocus() {
    // One-shot latching would kill keyboard shortcuts after focus loss
    // (click away → click plot → shortcuts dead). Re-request whenever
    // unfocused instead.
    _isReachedByKey.value = false;
    if (_focusNode.hasFocus) return;
    if (_focusNode.canRequestFocus) {
      _focusNode.requestFocus();
    }
  }

  /// Alpha applied to non-selected series.
  ///
  /// It goes from 1.0 to [InteractionHandler.dimmedAlpha] when a series is
  /// selected, and back when none is. The [highlightedSeries] keep their own.
  double get nonSelectedAlpha =>
      1.0 -
      (1.0 - InteractionHandler.dimmedAlpha) * _seriesHighlightValue.value;

  void _animateHighlight(double from, double to) {
    _highlightFrom = from;
    _highlightTo = to;
    if (_highlightTicker == null) {
      const duration = Duration(milliseconds: 200);
      _highlightTicker = createTicker((elapsed) {
        final t = (elapsed.inMicroseconds / duration.inMicroseconds)
            .clamp(0.0, 1.0)
            .toDouble();
        _seriesHighlightValue.value =
            _highlightFrom + (_highlightTo - _highlightFrom) * t;
        if (t >= 1.0) {
          _highlightTicker?.stop();
        }
      });
    } else {
      _highlightTicker!.stop();
    }
    _highlightTicker!.start();
  }

  /// Stops the effects, disposes the highlight ticker, focus node,
  /// and the highlight signal. Call from `dispose()` before super.
  void disposePlotLifecycle() {
    _selectionEffectStop?.call();
    _highlightTicker?.stop();
    _highlightTicker?.dispose();
    _focusNode.dispose();
    _isReachedByKey.dispose();
    _seriesHighlightValue.dispose();
  }
}
