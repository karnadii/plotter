part of 'curve_sampler.dart';

SampledCurve? _lookup(
  LinkedHashMap<_CacheKey, _CacheEntry> cache,
  _CacheKey key,
) {
  final entry = cache.remove(key);
  if (entry == null) return null;
  // Re-insert at the end so this entry is the most-recently-used.
  cache[key] = entry;
  return entry.curve;
}

void _insert(
  LinkedHashMap<_CacheKey, _CacheEntry> cache,
  CurveCacheHolder holder,
  _CacheKey key,
  SampledCurve sampler,
) {
  holder._trackInsert(cache, key, _CacheEntry(sampler), _curveEntryWeight);
  if (cache.length > holder.maxPerKind) {
    holder._trackEvictOldest(cache, _curveEntryWeight);
  }
  _evictHolderIfOverCap(holder);
}

void _evictHolderIfOverCap(CurveCacheHolder holder) {
  // Byte-weighted eviction. Count-only pressure let a few
  // contour grids (each ~90× a curve) crowd out cheap curves under
  // the same entry cap. The victim is now the heaviest cache;
  // ties fall back to longest, preserving the old order among
  // equals. Loops until both caps hold — one insert can add a whole
  // grid — but the last entry always stands so a single heavy grid
  // stays cacheable instead of thrashing every frame.
  //
  // The over-cap check reads the incremental running counters
  // (`totalLength` is a field-sum, `totalWeight` a single int), so
  // the common under-cap path is O(1). Per-cache weights come from
  // the same counters; traversal happens only while shedding.
  while ((holder.totalLength > holder.maxTotal ||
          holder.totalWeight > holder.maxTotalWeight) &&
      holder.totalLength > 1) {
    LinkedHashMap<_CacheKey, dynamic>? target;
    var targetWeight = -1;
    var targetLength = -1;
    void consider(LinkedHashMap<_CacheKey, dynamic> cache) {
      final weight = holder._cachedWeightOf(cache);
      if (weight > targetWeight ||
          (weight == targetWeight && cache.length > targetLength)) {
        target = cache;
        targetWeight = weight;
        targetLength = cache.length;
      }
    }

    consider(holder.functionCache);
    consider(holder.parametricCache);
    consider(holder.polarCache);
    consider(holder.implicitCache);
    consider(holder.contourCache);
    final victim = target;
    if (victim == null || victim.isEmpty) break;
    final removed = victim.remove(victim.keys.first);
    if (removed is _CacheEntry) {
      holder._adjust(victim, -_curveEntryWeight(removed));
    } else if (removed is SampledSeries) {
      holder._adjust(victim, -_gridEntryWeight(removed));
    }
  }
}

/// Shared grid evaluation used by [sampleImplicit] and
/// [sampleContour]. Both walk a 2D grid over the viewport
/// (padded by [PlotConstants.overdrawRatio]) and evaluate the
/// rewritten 2D expression at each crossing.
///
/// Columns and rows are evenly spaced on the canvas, so a logarithmic axis
/// gets the same detail in every decade.
SampledGrid _sampleGrid({
  required PlotRenderContext ctx,
  required ExpressionParser parser,
  required PlotParameters parameters,
  required String expression,
  required YAxisSide yAxis,
  int? gridResolutionOverride,
  double stepScale = 1.0,
}) {
  final yRange = ctx.yRangeFor(yAxis);
  final scale = ctx.config.scale;
  final geometry = grid_kernel.implicitGridGeometry(
    x: AxisSpan(ctx.xRange.min, ctx.xRange.max, scale: scale.xScale),
    y: AxisSpan(yRange.min, yRange.max, scale: scale.yScale),
    canvasWidth: ctx.size.width,
    canvasHeight: ctx.size.height,
    gridResolutionOverride: gridResolutionOverride,
    stepScale: stepScale,
  );
  final columns = geometry.gridXCount;
  final rows = geometry.gridYCount;

  // Grid cells share one expression and differ only in x (swept) and y
  // (fixed per row). Evaluating each cell separately costs ~300 ms on a
  // 300×300 grid; a compiled batch per row compiles once and reuses the
  // evaluator, cutting resample time by an order of magnitude. This is
  // what keeps implicit/contour drags responsive after a cache miss.
  final xs = [
    for (var i = 0; i < columns; i++) geometry.x.at(i / (columns - 1)),
  ];
  final values = Float64List(columns * rows);
  final numericParams = Map<String, double>.from(parameters.values);
  for (var row = 0; row < rows; row++) {
    numericParams['y'] = geometry.y.at(row / (rows - 1));
    final rowValues = parser.valuesAt(expression, xs, numericParams);
    final offset = row * columns;
    for (var i = 0; i < columns; i++) {
      values[offset + i] = rowValues[i];
    }
  }

  return SampledGrid(
    values,
    columns: columns,
    rows: rows,
    x: geometry.x,
    y: geometry.y,
  );
}
