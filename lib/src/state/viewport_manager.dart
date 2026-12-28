import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../config/scale_spec.dart';
import '../config/viewport_spec.dart';
import '../rendering/resolved_config.dart';
import '../core/enums.dart';
import '../core/transforms.dart';
import '../rendering/plot_render_context.dart';
import '../rendering/pan_zoom.dart';
import 'view_position.dart';
import 'viewport_signal.dart';
part 'viewport_manager_helpers_part.dart';
part 'viewport_move_part.dart';

/// How much a turn of the wheel by [delta] pixels zooms.
///
/// One notch of a usual mouse is 100 pixels and zooms by a fifth. A trackpad
/// sends many small steps, which add up to the same.
double wheelZoomFactor(double delta) =>
    pow(1.2, -delta.clamp(-200, 200) / 100).toDouble();

/// Owns the [PanZoom] and [ResolvedConfig] signals
/// and exposes imperative methods to pan, zoom, animate, and
/// fit the data.
///
/// Constructed once by [PlotState]; reachable externally via
/// `PlotState.viewportManager` (or the matching field on
/// [PlotController]). Mutations go through
/// `panBy`, `zoomBy`, `resetViewport`, `animateTo`, or
/// `mutatePanZoom` so the signals stay in sync.
///
/// The manager also surfaces the warnings for log-scale
/// configs with non-positive bounds; see [updateConfig].
class ViewportManager {
  final ValueNotifier<PanZoom> _viewport;
  final bool _ownsViewport;
  final ValueNotifier<ResolvedConfig> _config;

  /// Reactive notifier that fires on every pan/zoom/animation update.
  ValueListenable<PanZoom> get panZoomSignal => _viewport;

  /// Reactive notifier for the resolved config.
  ValueListenable<ResolvedConfig> get configSignal => _config;

  /// Current viewport state (pan, zoom).
  PanZoom get panZoom => _viewport.value;

  /// Current resolved config.
  ResolvedConfig get config => _config.value;

  AnimationController? _animationController;
  CurvedAnimation? _animation;

  /// The move that is running, or null while the view stands still.
  _Move? _move;

  /// Optional callback invoked when the viewport changes (pan/zoom).
  final VoidCallback? onViewportChanged;

  /// Called when a move arrives, but not when it was cut short.
  ///
  /// The plot records the view for undo here. Undo and redo themselves pass
  /// `isReplay` to [moveTo], which leaves this out.
  final VoidCallback? onAnimationEnd;

  /// Whether the person asked for less motion. A move then arrives at once.
  final bool Function()? reducesMotion;

  /// Creates a manager seeded with [initialPanZoom] and [config];
  /// pass [panZoomNotifier] to share state across controllers.
  ViewportManager({
    PanZoom initialPanZoom = const PanZoom(),
    required ResolvedConfig config,
    ValueNotifier<PanZoom>? panZoomNotifier,
    this.onViewportChanged,
    this.onAnimationEnd,
    this.reducesMotion,
  }) : _viewport = panZoomNotifier ?? createViewportNotifier(initialPanZoom),
       _ownsViewport = panZoomNotifier == null,
       _config = ValueNotifier(config);

  /// Attaches the animation [vsync] ticker (call once from
  /// `initState`); pan/zoom animations are no-ops until this runs.
  /// A second call is a no-op so manager rebuilds (e.g. controller
  /// swaps) cannot leak a previous animation controller.
  void attach(TickerProvider vsync) {
    if (_animationController != null) return;
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: vsync,
    );
    _animation = CurvedAnimation(
      parent: _animationController!,
      curve: Curves.easeInOutCubic,
    );
    _animation!.addListener(_onAnimationTick);
    // A move that is stopped does not complete, so a held key records once,
    // where the view comes to rest.
    _animationController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) _arrive();
    });
  }

  /// Whether [dispose] has run; guards idempotence.
  bool _disposed = false;

  /// Releases the animation and signal notifiers; idempotent.
  void dispose() {
    // B-ix: dispose the CurvedAnimation explicitly. The AnimationController
    // does not own the CurvedAnimation parent (the parent holds a
    // listener that drives the viewport signal), so dropping only
    // the controller leaks the curved-animation subscription.
    // Idempotent: a second call is a no-op (ValueNotifier.dispose()
    // asserts in debug mode when called twice). Owned notifiers are
    // always disposed, even when attach() never ran (e.g. managers
    // built in unit tests without a ticker).
    if (_disposed) return;
    _disposed = true;
    _animation?.dispose();
    _animationController?.dispose();
    _animation = null;
    _animationController = null;
    _move = null;
    if (_ownsViewport) _viewport.dispose();
    _config.dispose();
  }

  /// Swaps in a new resolved [config] and warns when a logarithmic
  /// axis is paired with a non-positive bound (will be clamped).
  void updateConfig(ResolvedConfig config) {
    if (config.scale.xScale == ScaleType.logarithmic &&
        config.viewport.xMin <= 0) {
      debugPrint(
        'Plotter warning: logarithmic X scale used with non-positive '
        'xMin (${config.viewport.xMin}), values will be clamped',
      );
    }
    if (config.scale.yScale == ScaleType.logarithmic &&
        config.viewport.yMin <= 0) {
      debugPrint(
        'Plotter warning: logarithmic Y scale used with non-positive '
        'yMin (${config.viewport.yMin}), values will be clamped',
      );
    }
    // Someone else chose other bounds, which a running move must not undo.
    if (config.viewport != _config.value.viewport) {
      _move = _move?.within(config.viewport);
    }
    _config.value = config;
  }

  /// Animates the viewport back to the default identity pan/zoom.
  void resetViewport() {
    animateTo(const PanZoom());
  }

  /// Sets the viewport immediately; clamped to the config bounds
  /// unless [clamp] is false. A move that is running ends here.
  ///
  /// The value is committed synchronously so same-frame reads (sampling,
  /// undo-history seeding, clamp checks) see it. Only listener notification
  /// is deferred when called mid-build, because Flutter forbids marking an
  /// element outside the current build target dirty during build (a host
  /// listener that writes a `TextEditingController` would otherwise throw).
  void setViewport(PanZoom newViewport, {bool clamp = true}) {
    stopAnimation();
    final next = clamp ? PanZoom.clamp(newViewport, config) : newViewport;
    if (next == _viewport.value) return;
    _publish(next);
    onViewportChanged?.call();
  }

  void _publish(PanZoom next) {
    final notifier = _viewport;
    if (notifier is DeferredNotifyValueNotifier<PanZoom>) {
      notifier.publish(next, deferNotification: isInFramePipelinePhase);
    } else {
      notifier.value = next; // externally supplied plain notifier
    }
  }

  /// Moves the view to [target] within the bounds it has, or is going to.
  void animateTo(PanZoom target) =>
      moveTo((bounds: goal.bounds, panZoom: target));

  /// Moves the view to [target], from what it shows now.
  ///
  /// Other bounds need the [canvas] size, as an axis with a locked aspect ratio
  /// shows more than its bounds. Without one the view is there at once.
  /// [isReplay] is for undo and redo, which must not be recorded again.
  void moveTo(ViewPosition target, {Size? canvas, bool isReplay = false}) {
    final controller = _animationController;
    if (controller == null) return;
    final there = config.copyWith(viewport: target.bounds);
    final move = _Move(
      from: position,
      to: (
        bounds: target.bounds,
        panZoom: PanZoom.clamp(target.panZoom, there),
      ),
      isReplay: isReplay,
    );
    // Also when the view is there already, an older move could still take it
    // elsewhere.
    stopAnimation();
    if (move.from == move.to) return;
    if (move.from.bounds != move.to.bounds && canvas != null) {
      move.windows = (
        from: _windowOf(config, move.from.panZoom, canvas),
        to: _windowOf(there, move.to.panZoom, canvas),
      );
    }
    _move = move;
    final jumps =
        (reducesMotion?.call() ?? false) ||
        (move.from.bounds != move.to.bounds && move.windows == null);
    if (jumps) {
      _show(move.to);
      _arrive();
    } else {
      controller.forward(from: 0);
    }
  }

  /// Stops a running move where it is. Returns whether there was one.
  bool stopAnimation() {
    final isMoving = _move != null;
    _move = null;
    if (isMoving) _animationController?.stop();
    return isMoving;
  }

  void _onAnimationTick() {
    final move = _move;
    final animation = _animation;
    if (move == null || animation == null) return;
    _show(move.at(animation.value, config.scale));
  }

  void _arrive() {
    final move = _move;
    _move = null;
    if (move != null && !move.isReplay) onAnimationEnd?.call();
  }

  void _show(ViewPosition next) {
    if (next.bounds != config.viewport) {
      _config.value = config.copyWith(viewport: next.bounds);
    }
    _publish(PanZoom.clamp(next.panZoom, config));
    onViewportChanged?.call();
  }

  /// What the plot shows now.
  ViewPosition get position => (bounds: config.viewport, panZoom: panZoom);

  /// Where the view is going, or where it is while nothing moves.
  ViewPosition get goal => _move?.to ?? position;

  /// The pan and zoom of [goal]. Quick key presses add up from here.
  PanZoom get destination => goal.panZoom;

  /// Whether a move is running that undo has not seen yet.
  bool get hasUnrecordedMove => _move != null && !_move!.isReplay;

  /// The pan and zoom that show at [to] what [start] shows at [from], both on
  /// a canvas of [size].
  ///
  /// Every gesture is this one step. A drag keeps the zoom, a wheel keeps the
  /// place, and a pinch changes both. It works in canvas distances, so a log
  /// axis moves by decades.
  PanZoom moved(
    PanZoom start,
    Size size, {
    required Offset from,
    required Offset to,
    double? zoom,
  }) {
    final before = PlotRenderContext(config, start, size);
    final data = before.dataRect;
    if (data.width <= 0 || data.height <= 0) return start;
    final target = PanZoom(zoom: clampZoom(zoom ?? start.zoom));
    final after = target.zoom == start.zoom
        ? before
        : PlotRenderContext(config, target, size);
    // Without a pan the center of the view stays where it is at any zoom.
    double shift(double was, double range, double will, double newRange) =>
        was * range - will * newRange - (range - newRange) / 2;
    final fromX = (from.dx - data.left) / data.width;
    final toX = (to.dx - data.left) / data.width;
    final fromY = (data.bottom - from.dy) / data.height;
    final toY = (data.bottom - to.dy) / data.height;
    return PanZoom(
      zoom: target.zoom,
      panX:
          start.panX + shift(fromX, before.worldRangeX, toX, after.worldRangeX),
      panY:
          start.panY + shift(fromY, before.worldRangeY, toY, after.worldRangeY),
    );
  }

  /// Whether the wheel can still zoom by [factor].
  bool canZoomAt(double factor) {
    final interaction = config.interaction;
    return interaction.enableZoom &&
        interaction.enableScrollZoom &&
        clampZoom(panZoom.zoom * factor) != panZoom.zoom;
  }

  /// Zooms by [factor] and keeps what is at [position] of the canvas in place.
  void zoomAt(Offset position, Size size, double factor) {
    setViewport(
      moved(
        panZoom,
        size,
        from: position,
        to: position,
        zoom: panZoom.zoom * factor,
      ),
    );
  }
}
