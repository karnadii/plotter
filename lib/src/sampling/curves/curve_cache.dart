// Per-instance holder for the curve sampler's LRU caches plus the
// library-private `_CacheKey` / `_CacheEntry` types it indexes by.
//
// `CurveCacheHolder` is intentionally public so a parser can own one
// instance, but its fields reference the library-private `_CacheKey` /
// `_CacheEntry` types. The holder is a construction-only contract —
// callers never see those fields directly.
//
// ignore_for_file: library_private_types_in_public_api
part of 'curve_sampler.dart';

/// Quantizes a cache-key coordinate into bins of [step] units so subpixel
/// pans/zooms hit the same entry instead of resampling every frame.
/// Sampling itself keeps exact values — only key comparison is quantized,
/// and the render path re-projects cached math coordinates through the
/// live viewport, so a quantized hit still paints exactly. Non-finite or
/// huge magnitudes pass through untouched (NaN never equals; `round()`
/// would throw on infinities).
///
/// Applied to the viewport-geometry fields ([_CacheKey.xMin],
/// [_CacheKey.xRange], the canvas size, and the `adjusted*`
/// pan/zoom carriers — for parametric/polar curves `xMin`/`xRange`
/// hold the parameter range, so only the `adjusted*` fields observe
/// panning). Padding, axes, scale, and parameters stay exact.
double _quantizeCacheCoordinate(double v, [double step = 0.5]) =>
    PlotMath.quantizeToStep(v, step);

/// The sampler only overdraws [PlotConstants.overdrawRatio] × range on
/// each side. A key bin wider than that margin would let two viewports share
/// an entry while the second one looks mostly outside of it, so the bin is never
/// wider than the overdraw.
///
/// Progressive (interactive) frames use a *relative* bin instead
/// ([_progressiveBinRatio] of the range): a continuous pan or zoom moves the
/// window by well under a bin per frame, so most frames share the entry
/// sampled a few frames earlier. For window-anchored (function / implicit)
/// samples a quarter of the overdraw margin keeps the worst case (window
/// shifted by one bin and range grown by one bin) inside the 20 % overdraw.
/// The settled frame that follows keys exactly as before.
double _cacheQuantStep(
  double range, {
  bool progressive = false,
  double binRatio = _windowBinRatio,
}) {
  final margin = range * PlotConstants.overdrawRatio;
  if (!(margin.isFinite && margin > 0)) return 0.5;
  if (!progressive) return math.min(0.5, margin);
  // Derive the step from the range *bin*, not the raw range: two keys in the
  // same range bin must also agree on the min step, or a pure pan with a
  // slightly different range would never share an entry.
  final bin = _progressiveRangeBin(range, binRatio);
  final representative = bin.isFinite
      ? math.exp(bin * math.log(1 + binRatio))
      : range;
  return representative * binRatio;
}

/// Relative bin for window-anchored samples (function, implicit, contour):
/// a quarter of [PlotConstants.overdrawRatio], so a shift of one bin plus a
/// range growth of one bin stays inside the sampled overdraw.
const double _windowBinRatio = PlotConstants.overdrawRatio / 4;

/// Relative bin for parameter-space samples (parametric, polar). Their
/// geometry is viewport-independent: only the screen-space refinement density
/// varies with zoom, and a quarter-wide bin changes it imperceptibly while
/// the view is moving. The settled frame re-keys exactly.
const double _parameterBinRatio = 0.25;

/// Geometric bin index for a viewport [range] on progressive frames.
///
/// A range cannot be quantized with a step proportional to itself (the
/// quotient is constant, so the key degenerates to the exact value). Bins of
/// `1 + binRatio` growth make a zoom of a few percent per frame hit the same
/// entry.
double _progressiveRangeBin(double range, double binRatio) {
  if (!range.isFinite || range <= 0) return range;
  return (math.log(range) / math.log(1 + binRatio)).round().toDouble();
}

class _CacheKey {
  final String expression;

  /// For [FunctionSeries] this is the visible x-axis min (`adjustedXMin`).
  /// For [ParametricSeries] and [PolarSeries] this is the parameter (t/θ)
  /// min — *not* the x-axis viewport. See also [adjustedXMin].
  final double xMin;

  /// Same dual-nature as [xMin]: x-axis range for functions, parameter
  /// range for parametric/polar.
  final double xRange;

  final double canvasWidth;
  final double canvasHeight;

  /// The actual visible x-axis min after accounting for pan and zoom.
  /// Included so that parametric/polar series invalidate their cache
  /// on horizontal pan/zoom (which [xMin] alone does not capture
  /// because it holds the parameter t/θ range for those kinds).
  final double adjustedXMin;

  /// The actual visible x-axis range (max - min) after pan and zoom.
  final double adjustedXRange;

  final double adjustedYMin;
  final double adjustedYRange;
  final double padLeft;
  final double padTop;
  final double padRight;
  final double padBottom;
  final YAxisSide yAxis;
  final SecondaryAxisSpec? rightYAxis;
  final ScaleSpec scale;
  final bool? lockAspectRatio;
  final int parserId;

  /// Parser state generation. Stateless parsers report 0; stateful
  /// parsers bump it on every scope rebinding so entries sampled under
  /// an older program never collide with the new one — keyed alongside
  /// [parserId], which alone cannot observe in-place state changes.
  final int cacheGeneration;
  final PlotParameters parameters;

  /// True for polar/parametric series, where [xMin]/[xRange] hold the
  /// animated parameter range. Those must be keyed exactly — quantizing
  /// them to 0.5 makes an animated θ/t sweep resample only at 0.5-radian
  /// boundaries, producing a visibly stepped curve while the slider moves
  /// smoothly. Viewport geometry ([adjustedXMin] etc.) is also keyed
  /// exactly for these series (see [_quantizedViewportCoord]).
  final bool parameterSpace;

  /// Base-grid scale. Interactive (progressive) frames use a coarser grid
  /// than settled frames, so they must never share a cached curve.
  final double stepScale;

  /// Whether POIs were refined to calculator precision. Interactive frames
  /// skip that pass, so they must not be served from a settled cache entry.
  final bool buildPois;

  const _CacheKey({
    required this.expression,
    required this.xMin,
    required this.xRange,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.adjustedXMin,
    required this.adjustedXRange,
    required this.adjustedYMin,
    required this.adjustedYRange,
    required this.padLeft,
    required this.padTop,
    required this.padRight,
    required this.padBottom,
    required this.yAxis,
    required this.rightYAxis,
    required this.scale,
    required this.lockAspectRatio,
    required this.parserId,
    required this.cacheGeneration,
    required this.parameters,
    this.parameterSpace = false,
    this.stepScale = 1.0,
    this.buildPois = true,
  });

  /// Bin width for world-space coordinates, derived from the matching
  /// range so a shared bin is always inside the sampler's overdraw margin.
  /// Parameter-space [xMin]/[xRange] bypass this and are keyed exactly.
  double _quantizedWorldCoord(double v, double range) =>
      _quantizeCacheCoordinate(
        v,
        _cacheQuantStep(range, progressive: _progressive, binRatio: _binRatio),
      );

  /// Relative bin width for progressive frames (see [_cacheQuantStep]).
  double get _binRatio => parameterSpace ? _parameterBinRatio : _windowBinRatio;

  /// Interactive frames (coarser [stepScale]) trade exact window matching
  /// for cache reuse; see [_cacheQuantStep].
  bool get _progressive => stepScale < 1.0;

  /// Key for a viewport range. Progressive frames use geometric bins; settled
  /// frames are exact for parameter-space series and rounded within the overdraw
  /// for function-space ones.
  double _quantizedRange(double range) {
    if (_progressive) return _progressiveRangeBin(range, _binRatio);
    return parameterSpace ? range : _quantizedWorldCoord(range, range);
  }

  /// Viewport geometry is keyed exactly for parameter-space series because
  /// their screen-space refinement is zoom-dependent: a quantized range
  /// would reuse a curve refined for a different zoom and make the
  /// smoothness step as the window changes size. Function curves keep the
  /// overdraw-aware quantized key (their samples are viewport-independent).
  ///
  /// Progressive frames relax this: the t/θ base grid is viewport-independent
  /// and only the screen-space refinement varies, so a window within a few
  /// fraction of the range reuses the cached curve and the settled frame re-keys
  /// exactly.
  double _quantizedViewportCoord(double v, double range) =>
      parameterSpace && !_progressive ? v : _quantizedWorldCoord(v, range);

  /// Only [SecondaryAxisSpec.yMin] / [SecondaryAxisSpec.yMax] affect the
  /// right-axis projection. Keying the whole spec makes cosmetic-only
  /// changes (label, colors, styles) force a full resample.
  (double, double)? get _rightYAxisKey =>
      rightYAxis == null ? null : (rightYAxis!.yMin, rightYAxis!.yMax);

  @override
  int get hashCode => Object.hash(
    expression,
    parameterSpace ? xMin : _quantizedWorldCoord(xMin, xRange),
    parameterSpace ? xRange : _quantizedRange(xRange),
    _quantizeCacheCoordinate(canvasWidth),
    _quantizeCacheCoordinate(canvasHeight),
    _quantizedViewportCoord(adjustedXMin, adjustedXRange),
    _quantizedRange(adjustedXRange),
    _quantizedViewportCoord(adjustedYMin, adjustedYRange),
    _quantizedRange(adjustedYRange),
    padLeft,
    padTop,
    padRight,
    padBottom,
    yAxis.index,
    _rightYAxisKey,
    scale,
    lockAspectRatio,
    parserId,
    cacheGeneration,
    // Object.hash caps at 20 positional arguments; nest the tail fields.
    Object.hash(parameters, stepScale, buildPois),
  );

  @override
  bool operator ==(Object other) =>
      other is _CacheKey &&
      expression == other.expression &&
      parameterSpace == other.parameterSpace &&
      (parameterSpace ? xMin : _quantizedWorldCoord(xMin, xRange)) ==
          (parameterSpace
              ? other.xMin
              : other._quantizedWorldCoord(other.xMin, other.xRange)) &&
      (parameterSpace ? xRange : _quantizedRange(xRange)) ==
          (parameterSpace
              ? other.xRange
              : other._quantizedRange(other.xRange)) &&
      _quantizeCacheCoordinate(canvasWidth) ==
          _quantizeCacheCoordinate(other.canvasWidth) &&
      _quantizeCacheCoordinate(canvasHeight) ==
          _quantizeCacheCoordinate(other.canvasHeight) &&
      _quantizedViewportCoord(adjustedXMin, adjustedXRange) ==
          other._quantizedViewportCoord(
            other.adjustedXMin,
            other.adjustedXRange,
          ) &&
      _quantizedRange(adjustedXRange) ==
          other._quantizedRange(other.adjustedXRange) &&
      _quantizedViewportCoord(adjustedYMin, adjustedYRange) ==
          other._quantizedViewportCoord(
            other.adjustedYMin,
            other.adjustedYRange,
          ) &&
      _quantizedRange(adjustedYRange) ==
          other._quantizedRange(other.adjustedYRange) &&
      padLeft == other.padLeft &&
      padTop == other.padTop &&
      padRight == other.padRight &&
      padBottom == other.padBottom &&
      yAxis == other.yAxis &&
      _rightYAxisKey == other._rightYAxisKey &&
      scale == other.scale &&
      lockAspectRatio == other.lockAspectRatio &&
      parserId == other.parserId &&
      cacheGeneration == other.cacheGeneration &&
      parameters == other.parameters &&
      stepScale == other.stepScale &&
      buildPois == other.buildPois;
}

class _CacheEntry {
  final SampledCurve curve;
  _CacheEntry(this.curve);
}

/// Per-instance holder for the curve sampler's LRU caches.
///
/// Every sampler creates one of its own.
class CurveCacheHolder {
  /// Creates a holder with per-kind [maxPerKind] and total [maxTotal]
  /// LRU caps (total defaults to `4 * maxPerKind`).
  CurveCacheHolder({this.maxPerKind = 32, int? maxTotal, int? maxTotalWeight})
    : maxTotal = maxTotal ?? maxPerKind * 4,
      maxTotalWeight =
          maxTotalWeight ??
          (maxTotal ?? maxPerKind * 4) *
              PlotConstants.maxSamplingPoints *
              doublesPerCurvePoint {
    assert(maxPerKind > 0);
    assert(this.maxTotal >= maxPerKind);
    assert(this.maxTotalWeight > 0);
  }

  /// Soft cap per cache kind (function / parametric / polar / implicit).
  final int maxPerKind;

  /// Hard total cap across all five caches in this holder.
  final int maxTotal;

  /// Hard total weight budget across all five caches, in doubles
  /// (≈ bytes/8). Defaults to `maxTotal` worst-case curves
  /// (`maxSamplingPoints` points each): curve-only workloads behave
  /// as before, while grid entries (a full contour grid is ~90× a
  /// curve) trigger weight-based shedding of the heaviest cache.
  ///
  /// Deliberately conservative: this budget prices every curve at its worst case
  /// instead of actual occupancy. Occupancy-priced budgets were
  /// rejected — worst-case pricing keeps admission O(1) and stable
  /// under animation, with no code change.
  final int maxTotalWeight;

  /// Doubles charged per curve point (mathX, mathY, validity/overhead).
  /// Order-of-magnitude fairness, not accounting precision: a
  /// `SampledPoint` object costs ~3-4 doubles on the heap.
  static const int doublesPerCurvePoint = 3;

  /// LRU cache of sampled function curves keyed by viewport+expression.
  final LinkedHashMap<_CacheKey, _CacheEntry> functionCache = LinkedHashMap();

  /// LRU cache of sampled parametric curves keyed by viewport+expression.
  final LinkedHashMap<_CacheKey, _CacheEntry> parametricCache = LinkedHashMap();

  /// LRU cache of sampled polar curves keyed by viewport+expression.
  final LinkedHashMap<_CacheKey, _CacheEntry> polarCache = LinkedHashMap();

  /// LRU cache of sampled implicit-equation surfaces keyed by viewport+expression.
  final LinkedHashMap<_CacheKey, SampledImplicitSeries> implicitCache =
      LinkedHashMap();

  /// LRU cache of sampled implicit-equation contours keyed by viewport+expression.
  final LinkedHashMap<_CacheKey, SampledContourSeries> contourCache =
      LinkedHashMap();

  /// Total number of entries across all five caches.
  int get totalLength =>
      functionCache.length +
      parametricCache.length +
      polarCache.length +
      implicitCache.length +
      contourCache.length;

  /// Running weight total across all five caches, in doubles.
  ///
  /// Maintained incrementally by [_trackInsert] / [_trackEvictOldest]
  /// alongside the per-cache slots below — every mutation path routes
  /// through them, so this never drifts from a full traversal. Hit
  /// promotion ([CurveSampling._lookup] remove-then-reinsert) is
  /// weight-neutral and bypasses tracking deliberately.
  int get totalWeight => _weight;

  int _weight = 0;
  int _functionWeight = 0;
  int _parametricWeight = 0;
  int _polarWeight = 0;
  int _implicitWeight = 0;
  int _contourWeight = 0;

  /// Weight currently charged to [cache] (victim selection reads this
  /// instead of traversing the cache).
  int _cachedWeightOf(LinkedHashMap<_CacheKey, dynamic> cache) {
    if (identical(cache, functionCache)) return _functionWeight;
    if (identical(cache, parametricCache)) return _parametricWeight;
    if (identical(cache, polarCache)) return _polarWeight;
    if (identical(cache, implicitCache)) return _implicitWeight;
    if (identical(cache, contourCache)) return _contourWeight;
    return 0;
  }

  void _adjust(LinkedHashMap<_CacheKey, dynamic> cache, int delta) {
    _weight += delta;
    if (identical(cache, functionCache)) {
      _functionWeight += delta;
    } else if (identical(cache, parametricCache)) {
      _parametricWeight += delta;
    } else if (identical(cache, polarCache)) {
      _polarWeight += delta;
    } else if (identical(cache, implicitCache)) {
      _implicitWeight += delta;
    } else if (identical(cache, contourCache)) {
      _contourWeight += delta;
    }
  }

  /// Records an insert into [cache], charging [weigh] and crediting any
  /// overwritten entry so the running counters never drift.
  void _trackInsert<T>(
    LinkedHashMap<_CacheKey, T> cache,
    _CacheKey key,
    T value,
    int Function(T) weigh,
  ) {
    final old = cache[key];
    if (old != null) _adjust(cache, -weigh(old));
    cache[key] = value;
    _adjust(cache, weigh(value));
  }

  /// Evicts the least-recently-used entry of [cache], crediting its
  /// weight. Returns the evicted value, or null when empty.
  T? _trackEvictOldest<T>(
    LinkedHashMap<_CacheKey, T> cache,
    int Function(T) weigh,
  ) {
    if (cache.isEmpty) return null;
    final removed = cache.remove(cache.keys.first);
    if (removed != null) _adjust(cache, -weigh(removed));
    return removed;
  }
}

/// Weight of one curve-cache entry in doubles (see [totalWeight]).
int _curveEntryWeight(_CacheEntry entry) =>
    entry.curve.points.length * CurveCacheHolder.doublesPerCurvePoint +
    entry.curve.segmentStarts.length;

/// Weight of one grid-cache entry in doubles: exact `Float64List` cells.
int _gridEntryWeight(SampledSeries value) => switch (value) {
  SampledImplicitSeries(:final grid) => grid.values.length,
  SampledContourSeries(:final grid) => grid.values.length,
  _ => 0,
};
