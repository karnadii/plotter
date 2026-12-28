import '../frame/plot_frame.dart';
import '../sampling/plot_sampler.dart';
import '../sampling/sync_expression_sampler.dart';

/// Marker default for `Plot.sampler` / `StaticPlot.sampler`.
///
/// The state of the widget swaps it for a [SyncExpressionSampler] of its own (see
/// [resolve]). With a shared one, two plots on a screen would push each other's
/// curves out of its cache on every frame.
///
/// Calling [sample] directly (a host reading `plot.sampler`) falls back to a
/// shared sampler so the marker is still a working [PlotSampler].
final class WidgetScopedSampler implements PlotSampler {
  WidgetScopedSampler._();

  /// The single marker instance.
  static final WidgetScopedSampler instance = WidgetScopedSampler._();

  static final SyncExpressionSampler _fallback = SyncExpressionSampler();

  /// Returns [declared] unless it is the marker, in which case the sampler
  /// produced by [owned] (a per-`State` lazily created instance) is used.
  static PlotSampler resolve(
    PlotSampler declared,
    SyncExpressionSampler Function() owned,
  ) => identical(declared, instance) ? owned() : declared;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) =>
      _fallback.sample(request);
}
