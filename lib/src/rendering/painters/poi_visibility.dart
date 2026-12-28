import '../../core/enums.dart';
import '../../series/plot_series.dart';

/// Whether [series]'s POIs should be visible / tappable right now.
///
/// Combines the per-series gate (`SeriesStyle.showPois`)
/// with the `PlotInteraction.poiVisibility` configuration and the
/// selected series state.
bool isPoiVisible(
  PlotSeries series,
  PoiVisibility visibility,
  List<PlotSeries> selectedSeries,
) {
  return switch (visibility) {
    PoiVisibility.none => false,
    PoiVisibility.always => series.style?.showPois ?? true,
    PoiVisibility.onSelected => selectedSeries.any(series.sameSeriesAs),
  };
}
