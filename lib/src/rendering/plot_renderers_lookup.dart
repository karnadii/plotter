import '../core/enums.dart';
import '../frame/plot_frame.dart';
import '../series/plot_series.dart';
import 'built_in_chrome_renderers.dart';
import 'chrome_renderer.dart';
import 'interfaces/plot_renderers.dart';
import 'interfaces/series_renderer.dart';
import 'interfaces/series_renderer_registry.dart';

/// Resolution helpers that layer per-plot [PlotRenderers] overrides over the
/// built-in series and chrome registries.
extension PlotRenderersLookup on PlotRenderers {
  /// Returns the active renderer for chrome [layer], falling back to the
  /// built-in pass when no override is registered.
  ChromeRenderer chromeFor(ChromeLayer layer) =>
      chrome[layer] ?? builtInChromeRenderers[layer]!;

  /// Returns the renderer for [value], preferring this plot's [series] map
  /// over the global built-in registry.
  SeriesRenderer? rendererFor(PlotSeries value) =>
      series[value.runtimeType] ?? SeriesRendererRegistry.rendererFor(value);

  /// Returns the renderer for [sampled], checking overrides on both the
  /// sampled runtime type and the originating [SampledSeries.source] type.
  SeriesRenderer? rendererForSample(SampledSeries sampled) =>
      series[sampled.runtimeType] ?? rendererFor(sampled.source);

  /// Whether [sampled] is drawn between the grid and the axes.
  bool isBackdrop(SampledSeries sampled) =>
      sampled.source.visible &&
      (rendererForSample(sampled)?.isBackdrop(sampled) ?? false);

  /// Whether [frame] needs separate `PaintPass`es.
  bool hasBackdrop(PlotFrame frame) => frame.series.any(isBackdrop);
}
