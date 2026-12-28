part of 'plot_frame.dart';

/// Base for series that have been sampled for a specific viewport.
///
/// Open so hosts can define custom sampled representations for their own
/// [PlotSeries] subtypes; built-in subsystems use exhaustive switches over
/// the known subtypes with a fail-soft default.
abstract class SampledSeries extends Equatable {
  /// Creates a sampled representation of [source].
  const SampledSeries(this.source);

  /// The original [PlotSeries] this sample was derived from.
  final PlotSeries source;

  /// World-space X extent this sample contributes to fitting, or `null` when
  /// it has none. The built-in series are fitted by walking their geometry
  /// instead; this hook is how a host-defined series takes part in auto-fit
  /// (produce it in `SeriesRenderer.sample`). Auto-fit reads it from a sample
  /// taken before the window is fitted, so it must not depend on the window,
  /// and a fit needs both axes: give `xExtent` and `yExtent` together.
  ViewportRange? get xExtent => null;

  /// World-space Y extent this sample contributes to fitting; see [xExtent].
  ViewportRange? get yExtent => null;

  /// Points of interest (roots, extrema, intersections, …) a host sample
  /// exposes. They are tappable, and keyboard cycling (`[` / `]`) reaches the
  /// ones that carry a [SampledPoint.poiKind] (it names the point for screen
  /// readers). Empty by default. The built-in curves keep their POIs on
  /// `SampledCurveSeries.curve`.
  List<SampledPoint> get pointsOfInterest => const [];

  /// Whether this sample is a well-defined figure. A geometry series whose
  /// expressions evaluate to something non-finite, or to a degenerate shape
  /// (zero radius, a line through one point), stays in the frame so palette
  /// slots do not shift, but reports `false` here and paints, snaps and fits to
  /// nothing.
  bool get isDefined => true;

  @override
  List<Object?> get props => [source];
}

/// Sampled data for a raw (unsampled / source-rendered) series.
final class SampledRawSeries extends SampledSeries {
  /// Wraps [source]; rendering uses the source as-is with no preprocessing.
  const SampledRawSeries(super.source);
}

/// A nonpainting palette slot reserved for a hidden series.
///
/// Hidden sources are not evaluated, so this marker has no sampled geometry,
/// extents or points of interest. Consumers must not cast it to the sample
/// type of its underlying [source]; make the source visible to sample it.
final class SampledHiddenSeries extends SampledSeries {
  /// Reserves a slot for a non-visible [source]. Throws if it is visible.
  SampledHiddenSeries(super.source) {
    if (source.visible) {
      throw ArgumentError.value(
        source.visible,
        'source.visible',
        'must be false',
      );
    }
  }

  /// No sampled figure exists for this slot.
  @override
  bool get isDefined => false;
}
