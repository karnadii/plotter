part of 'plot_frame.dart';

/// Sampled data for a curve-style series (function, parametric, polar).
final class SampledCurveSeries extends SampledSeries {
  /// Wraps [source] with its sampled [curve] ready for rendering.
  const SampledCurveSeries(super.source, this.curve);

  /// The polyline / curve segments ready to render.
  final SampledCurve curve;

  @override
  List<Object?> get props => [source, curve];
}

/// One (x, upper, lower) sample of a [RegionBetweenSeries].
///
/// Samples are produced on a monotonic x grid by the sampler and are kept
/// x-sorted on [SampledRegionBetweenSeries]. All three coordinates are finite
/// math-space values; rows where either bound was invalid are dropped before
/// a sample is created.
final class RegionBetweenSample extends Equatable {
  /// X coordinate of the sample in math space.
  final double x;

  /// Upper bound value `y_upper(x)` in math space.
  final double upper;

  /// Lower bound value `y_lower(x)` in math space.
  final double lower;

  /// Creates a band sample at [x] with bounds [upper] and [lower].
  const RegionBetweenSample(this.x, this.upper, this.lower);

  @override
  List<Object?> get props => [x, upper, lower];
}

/// Sampled data for a between-curves region series.
///
/// Holds x-sorted [RegionBetweenSample] rows ready for the renderer to stitch
/// into a filled polygon (upper left-to-right, lower right-to-left).
final class SampledRegionBetweenSeries extends SampledSeries {
  /// X-sorted band samples produced by evaluating both bound expressions.
  final List<RegionBetweenSample> samples;

  /// Wraps [source] with its [samples].
  const SampledRegionBetweenSeries(super.source, this.samples);

  @override
  List<Object?> get props => [source, samples];
}

/// One sampled arrow in a vector field, in math coordinates.
final class VectorFieldSample extends Equatable {
  /// X coordinate of the sample point in math space.
  final double x;

  /// Y coordinate of the sample point in math space.
  final double y;

  /// Vector X component at ([x], [y]).
  final double dx;

  /// Vector Y component at ([x], [y]).
  final double dy;

  /// Pre-computed vector magnitude (`sqrt(dx*dx + dy*dy)`).
  final double magnitude;

  /// Builds a sample at ([x], [y]) with vector ([dx], [dy]) and pre-computed [magnitude].
  const VectorFieldSample(this.x, this.y, this.dx, this.dy, this.magnitude);

  @override
  List<Object?> get props => [x, y, dx, dy, magnitude];
}

/// One sampled direction segment in a slope field, in math coordinates.
final class SlopeFieldSample extends Equatable {
  /// Creates a slope-field sample at ([x], [y]) with normalized direction ([dx], [dy]).
  const SlopeFieldSample(this.x, this.y, this.dx, this.dy);

  /// X coordinate of the sample point in math space.
  final double x;

  /// Y coordinate of the sample point in math space.
  final double y;

  /// Normalized unit X direction component at ([x], [y]).
  final double dx;

  /// Normalized unit Y direction component at ([x], [y]).
  final double dy;

  @override
  List<Object?> get props => [x, y, dx, dy];
}

/// Sampled data for a slope-field series (grid of direction segments + optional trajectory curves).
final class SampledSlopeFieldSeries extends SampledSeries {
  /// Per-grid-cell slope samples (`x`, `y`, `dx`, `dy`).
  final List<SlopeFieldSample> field;

  /// Pre-integrated trajectory curves to overlay on the field.
  final List<SampledCurve> trajectories;

  /// Wraps [source] with a [field] grid plus optional [trajectories] curves.
  const SampledSlopeFieldSeries(super.source, this.field, this.trajectories);

  @override
  List<Object?> get props => [source, field, trajectories];
}

/// Sampled data for a vector-field series (regular grid of arrows).
final class SampledVectorFieldSeries extends SampledSeries {
  /// Per-grid-cell vector samples.
  final List<VectorFieldSample> samples;

  /// Min / max magnitude over the sampled viewport. Null when
  /// the renderer should fall back to
  /// [VectorFieldSeries.minMagnitude] /
  /// [VectorFieldSeries.maxMagnitude] or its own computed range.
  final double? computedMinMagnitude;

  /// Max magnitude over the sampled viewport; see [computedMinMagnitude].
  final double? computedMaxMagnitude;

  /// Wraps [source] with [samples] plus optional computed magnitude bounds.
  const SampledVectorFieldSeries(
    super.source,
    this.samples, {
    this.computedMinMagnitude,
    this.computedMaxMagnitude,
  });

  @override
  List<Object?> get props => [
    source,
    samples,
    computedMinMagnitude,
    computedMaxMagnitude,
  ];
}

/// One evaluated vector in a [SampledVectorSeries], in math coordinates.
final class SampledVector extends Equatable {
  /// Tail position in math space.
  final Offset origin;

  /// Displacement vector `(dx, dy)` in math space.
  final Offset delta;

  /// Creates a sampled vector at [origin] with displacement [delta].
  const SampledVector(this.origin, this.delta);

  /// Tip position (`origin + delta`) in math space.
  Offset get tip => origin + delta;

  /// Whether both [origin] and [tip] are finite and renderable.
  bool get isDefined => origin.isFinite && delta.isFinite && tip.isFinite;

  @override
  List<Object?> get props => [origin, delta];
}

/// Sampled [VectorSeries] carrying evaluated [vectors] in math coordinates.
final class SampledVectorSeries extends SampledSeries {
  /// Wraps [source] with its evaluated [vectors].
  const SampledVectorSeries(super.source, this.vectors);

  /// Evaluated vectors in drawing order.
  final List<SampledVector> vectors;

  @override
  List<Object?> get props => [source, vectors];
}
