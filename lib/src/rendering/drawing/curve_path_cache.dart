import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../core/enums.dart';
import '../../frame/sampled_curve.dart';
import '../plot_render_context.dart';

/// Keeps one projected path for each live sampled curve.
///
/// [SampledCurve] geometry is reused across parameter-only animation frames,
/// but the canvas projection is rebuilt by the renderer. An [Expando] keeps
/// this optimization weakly keyed so completed sampler caches do not acquire
/// another unbounded owner for native [Path] objects.
final Expando<_CurvePathEntry> _curvePathCache = Expando<_CurvePathEntry>();

/// Returns a projected solid or dashed path, reusing the previous equivalent
/// projection for [curve]. This is internal on purpose;
/// callers must treat the returned [Path] as renderer-owned and must not
/// mutate it.
///
/// Key-staleness invariant: the cache keys on [curve] identity plus the
/// projection ([context], [yAxis], [dashPattern], [phase]) — NOT on the
/// curve's point contents. [SampledCurve] must therefore never be mutated in
/// place after it is handed to a renderer; samplers must publish a new
/// [SampledCurve] instance for new data. Mutating points in place reuses the
/// stale projected path and renders the previous frame's geometry.
Path cachedCurvePath(
  SampledCurve curve,
  PlotRenderContext context,
  YAxisSide yAxis, {
  List<double>? dashPattern,
  double phase = 0,
}) {
  final cached = _curvePathCache[curve];
  if (cached != null && cached.matches(context, yAxis, dashPattern, phase)) {
    return cached.path;
  }

  final solid = dashPattern == null || dashPattern.isEmpty;
  if (cached != null && solid) {
    // Same sampled curve, new projection: a pan or zoom on a linear plot. Move
    // the existing native path instead of rebuilding it point by point.
    final moved = cached.reprojected(context, yAxis);
    if (moved != null) {
      _curvePathCache[curve] = moved;
      return moved.path;
    }
  }

  final path = solid
      ? curve.buildPath(context, yAxis)
      : curve.buildDashedPath(context, yAxis, dashPattern, phase: phase);
  _curvePathCache[curve] = _CurvePathEntry(
    context: context,
    yAxis: yAxis,
    dashPattern: dashPattern,
    phase: phase,
    path: path,
    // Only an exact solid build can anchor later reprojections.
    anchorContext: solid ? context : null,
    anchorPath: solid ? path : null,
  );
  return path;
}

/// Largest zoom ratio (per axis, either direction) a reprojection may span
/// before the path is rebuilt exactly. Reprojecting always starts from the
/// last exact build, so float error cannot accumulate; the bound keeps the
/// transformed geometry within the range where the old path's point density
/// is still appropriate for the new scale.
const double _maxReprojectionRatio = 2.0;

final class _CurvePathEntry {
  _CurvePathEntry({
    required this.context,
    required this.yAxis,
    required List<double>? dashPattern,
    required this.phase,
    required this.path,
    this.anchorContext,
    this.anchorPath,
  }) : dashPattern = dashPattern == null
           ? null
           : List<double>.unmodifiable(dashPattern);

  final PlotRenderContext context;
  final YAxisSide yAxis;
  final List<double>? dashPattern;
  final double phase;
  final Path path;

  /// The last exact solid build for this curve. Reprojections always start
  /// from here, never from a previous reprojection, so error cannot compound
  /// over a long gesture.
  final PlotRenderContext? anchorContext;
  final Path? anchorPath;

  bool matches(
    PlotRenderContext nextContext,
    YAxisSide nextYAxis,
    List<double>? nextPattern,
    double nextPhase,
  ) =>
      context == nextContext &&
      yAxis == nextYAxis &&
      // Epsilon compare: 1e-12 pan jitter in the dash phase would
      // otherwise bust the cache every frame during gestures.
      (phase - nextPhase).abs() < 1e-9 &&
      listEquals(dashPattern, nextPattern);

  /// Re-projects the anchored solid path into [next], or returns `null` when
  /// that is not exact: a different axis side, a non-affine (log) projection,
  /// or a zoom beyond [_maxReprojectionRatio] since the anchor.
  _CurvePathEntry? reprojected(PlotRenderContext next, YAxisSide nextYAxis) {
    final anchor = anchorContext;
    final base = anchorPath;
    if (anchor == null || base == null) return null;
    // The secondary axis projects through its own range, which the affine
    // map of the primary axis does not describe.
    if (nextYAxis != yAxis || nextYAxis == YAxisSide.right) return null;
    final affine = next.affineFrom(anchor);
    if (affine == null) return null;
    const hi = _maxReprojectionRatio;
    const lo = 1 / _maxReprojectionRatio;
    if (affine.sx > hi || affine.sx < lo || affine.sy > hi || affine.sy < lo) {
      return null;
    }
    final matrix = Float64List(16)
      ..[0] = affine.sx
      ..[5] = affine.sy
      ..[10] = 1
      ..[12] = affine.tx
      ..[13] = affine.ty
      ..[15] = 1;
    return _CurvePathEntry(
      context: next,
      yAxis: nextYAxis,
      dashPattern: null,
      phase: 0,
      path: base.transform(matrix),
      anchorContext: anchor,
      anchorPath: base,
    );
  }
}
