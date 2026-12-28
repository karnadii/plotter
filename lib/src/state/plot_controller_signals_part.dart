// Signal mirroring for PlotController, split out to keep the controller part
// under the file-size ceiling. Part of plot_controller.dart.
part of 'plot_controller.dart';

/// Keeps the controller-owned signals in step with the attached plot's
/// interaction handler.
extension _PlotControllerSignalMirror on PlotController {
  /// Copies [source] into [target] now and on every change, until
  /// [_unmirror] runs (which also resets [target] to [resting]).
  void _mirrorOne<T>(
    ValueListenable<T> source,
    ValueNotifier<T> target,
    T resting,
  ) {
    void copy() => target.value = source.value;
    source.addListener(copy);
    copy();
    _mirrorUndo.add(() {
      source.removeListener(copy);
      target.value = resting;
    });
  }

  void _mirror(InteractionHandler handler) {
    _mirrorOne(handler.snapResultSignal, _cursorSnap, null);
    _mirrorOne(handler.selectedPoiSignal, _activePoi, null);
    _mirrorOne(handler.hoveredPoiSignal, _hoveredPoi, null);
    _mirrorOne<List<PoiHit>>(handler.selectedPoisSignal, _pinnedPois, const []);
    _mirrorOne(
      handler.selectedSeriesPositionSignal,
      _selectedSeriesPosition,
      null,
    );
    _mirrorOne<MouseCursor>(
      handler.cursorSignal,
      _cursor,
      SystemMouseCursors.basic,
    );
    _mirrorOne(handler.mousePositionSignal, _pointer, null);
  }

  void _unmirror() {
    for (final undo in _mirrorUndo) {
      undo();
    }
    _mirrorUndo.clear();
  }
}
