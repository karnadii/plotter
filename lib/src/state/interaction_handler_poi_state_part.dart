part of 'interaction_handler.dart';

mixin _PoiSelectionState {
  final ValueNotifier<Offset?> _selectedSeriesPosition = ValueNotifier(null);

  /// Listenable for the canvas-space position at which the current series
  /// was selected (used to anchor the selected-series pill overlay).
  ValueListenable<Offset?> get selectedSeriesPositionSignal =>
      _selectedSeriesPosition;

  /// Currently selected point-of-interest, paired with its series.
  /// `null` when no POI is selected. Updated by [onTap] — when the
  /// user taps near a labeled marker, this becomes the hit; tapping
  /// blank space or the curve elsewhere clears it.
  final ValueNotifier<PoiHit?> _selectedPoi = ValueNotifier(null);

  /// Listenable for the currently selected point-of-interest (or `null`).
  ValueListenable<PoiHit?> get selectedPoiSignal => _selectedPoi;

  /// Currently selected point-of-interest, or `null` when none is selected.
  PoiHit? get activePoi => _selectedPoi.value;

  /// Currently hovered point-of-interest, paired with its series.
  /// `null` when no POI is hovered.
  final ValueNotifier<PoiHit?> _hoveredPoi = ValueNotifier(null);

  /// Listenable for the currently hovered point-of-interest (or `null`).
  ValueListenable<PoiHit?> get hoveredPoiSignal => _hoveredPoi;

  /// Currently hovered point-of-interest, or `null` when none is hovered.
  PoiHit? get hoveredPoi => _hoveredPoi.value;

  /// List of persistent/clicked points of interest.
  final ValueNotifier<List<PoiHit>> _selectedPois = ValueNotifier([]);

  /// Listenable for the persistent list of tapped points-of-interest.
  ValueListenable<List<PoiHit>> get selectedPoisSignal => _selectedPois;

  /// Persistent list of tapped points-of-interest.
  List<PoiHit> get pinnedPois => _selectedPois.value;

  /// Clears the current POI selection. Called when the user taps
  /// blank space or the plot is reset programmatically.
  void clearPoiSelection() {
    _selectedPoi.value = null;
    _selectedPois.value = const [];
  }

  /// Optional host hook for keyboard POI cycling. The callback receives
  /// `true` for "next" and `false` for "previous". [Plot] wires it because
  /// enumerating POIs needs the latest sampled frame, which lives on the
  /// widget state rather than on the handler.
  void Function(bool next)? onCyclePoi;

  /// Selects [hit] as the sole selected POI (keyboard cycling path).
  ///
  /// Tap selection accumulates multiple POIs; keyboard cycling intentionally
  /// moves a single highlight so the spoken readout stays unambiguous.
  void selectPoi(PoiHit hit) {
    _selectedPoi.value = hit;
    _selectedPois.value = [hit];
  }
}
