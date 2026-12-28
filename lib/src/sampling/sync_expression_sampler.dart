import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../series/plot_point.dart';
import '../series/plot_series.dart';
import '../series/series_style.dart';
import 'auto_fit/auto_fit.dart';
import 'auto_fit/curve_range.dart';
import 'auto_fit/fit_box.dart';
import 'auto_fit/series_bounds.dart';
import '../core/enums.dart';
import '../parsing/sweep_variable.dart';
import '../core/constants.dart';
import '../core/guards.dart';
import '../core/plot_conic.dart';
import '../parsing/math_parser.dart';
import '../parsing/safe_evaluation.dart';
import '../parsing/expression_parser.dart';
import 'curves/curve_sampler.dart';
import 'formula_check.dart';
import '../core/math/function_sampler_kernel.dart' as fn_kernel;
import 'batch/batch_curve_sampler.dart';
import '../config/viewport_spec.dart' as vp;
import '../rendering/interfaces/series_renderer_registry.dart';
import '../rendering/plot_render_context.dart';
import '../rendering/plot_renderers_lookup.dart';
import '../frame/plot_frame.dart';
import 'regression_fit.dart';
import '../series/plot_parameters.dart';
import 'plot_sampler.dart';
import '../frame/sampled_curve.dart';
import '../rendering/interfaces/series_sample_context.dart';

part 'sync_expression_sampler_series_part.dart';
part 'sync_expression_sampler_fields_part.dart';
part 'sync_expression_sampler_fit_part.dart';

/// Interactive per-curve density for a scene with [seriesCount] drawable
/// curves. Scenes at or below the knee keep the standard scale; larger scenes
/// reduce density with a square-root falloff so total work stays bounded.
double _interactiveStepScaleFor(int seriesCount) {
  final knee = PlotConstants.interactiveSeriesBudgetKnee;
  if (seriesCount <= knee) return PlotConstants.interactiveStepScale;
  final factor = math.sqrt(knee / seriesCount);
  return (PlotConstants.interactiveStepScale * factor).clamp(
    PlotConstants.minInteractiveStepScale,
    PlotConstants.interactiveStepScale,
  );
}

/// The default sampler. It reads formulas with `MathParser`, on the UI isolate.
///
/// Owns its own [CurveCacheHolder] so curve caches are isolated
/// per-sampler; two `SyncExpressionSampler` instances cannot evict
/// each other's cached curves.
final class SyncExpressionSampler implements PlotSampler {
  /// `const`-friendly constructor. [parser] overrides the default
  /// `MathParser`; [curveCacheSizePerKind] caps the LRU
  /// pool for each curve kind.
  SyncExpressionSampler({
    ExpressionParser? parser,
    int curveCacheSizePerKind = 32,
  }) : _parser = parser ?? MathParser(),
       _holder = CurveCacheHolder(maxPerKind: curveCacheSizePerKind);

  final ExpressionParser _parser;
  final CurveCacheHolder _holder;

  /// Last sampled wrappers, retained so a cache hit can keep the same
  /// [SampledSeries] owner across parameter-only frames. The projected path
  /// and repaint layers both use this identity to avoid waking an unchanged
  /// guide when an animated sibling changes.
  List<SampledSeries> _retainedSamples = const [];

  /// The parser backing this sampler. Useful for tests and
  /// for plugins that need to invoke the parser directly.
  ExpressionParser get parser => _parser;

  /// Cache pool owned by this sampler. Engine internals: not part of the
  /// public API (the type is not exported), kept for tests that inspect or
  /// shrink it.
  @visibleForTesting
  CurveCacheHolder get cacheHolder => _holder;

  /// Problems that were already printed.
  final Set<String> _explained = {};

  /// Prints [problem] once, so that an empty plot explains itself to the
  /// developer.
  PlotFrameDiagnostic? _explain(PlotFrameDiagnostic? problem) {
    if (kDebugMode && problem != null) {
      if (_explained.length > 200) _explained.clear();
      if (_explained.add(problem.message)) {
        debugPrint('plotter: ${problem.message}');
      }
    }
    return problem;
  }

  /// Samples [request] and returns the rendered [PlotFrame].
  /// Wraps the synchronous result in a [SynchronousFuture] so
  /// the call site can `await` without forcing async dispatch.
  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    return SynchronousFuture(_sampleFrameSync(request));
  }

  /// The view that shows the series of [request] well.
  ///
  /// Bounds that [viewport] gives are kept, and the others follow the series.
  /// Null when there is nothing to show. A frame carries the same view as
  /// [PlotFrame.fittedViewport] when the request leaves out a bound.
  vp.ViewportSpec? fit(
    PlotSampleRequest request, {
    vp.ViewportSpec viewport = const vp.ViewportSpec(),
  }) => _fit(request, viewport);

  PlotFrame _sampleFrameSync(PlotSampleRequest request) {
    final fittedViewport = request.config.viewport.isFitted
        ? _fit(request, request.config.viewport)
        : null;
    final effectiveConfig = fittedViewport == null
        ? request.config
        : request.config.copyWith(viewport: fittedViewport);
    final ctx = PlotRenderContext(
      effectiveConfig,
      request.panZoom,
      request.size,
    );
    // Progressive frame: an `interactive` pass uses a coarser base grid and
    // lets screen-space refinement restore detail only where it is needed.
    // The `settled` pass that follows when motion stops uses full resolution.
    final progressive = request.phase == PlotSamplingPhase.interactive;
    // POI refinement (Brent / golden-section) is expensive and invisible
    // during motion; the settled frame recomputes it at full precision.
    final buildPois = !progressive;
    // First diagnostic wins (same policy as the batch lane's `??=`
    // accumulation): one cause tag per frame keeps routing simple.
    PlotFrameDiagnostic? diagnostic;
    // A series with no renderer cannot be drawn; skip it and report why
    // instead of silently dropping it from the frame.
    final renderers = effectiveConfig.renderers;
    var drawableCount = 0;
    for (final series in request.spec.series) {
      if (!series.visible) continue;
      if (renderers.rendererFor(series) != null) {
        drawableCount++;
        diagnostic ??= _explain(
          formulaDiagnostic(series, _parser, request.parameters.values),
        );
        continue;
      }
      diagnostic ??= _explain(
        PlotFrameDiagnostic(
          cause: PlotFrameFailureCause.missingRenderer,
          message: 'No renderer registered for ${series.runtimeType}',
        ),
      );
    }
    // A scene with many animated curves shares one frame budget: each curve
    // independently picks its grid from the canvas width, so without this
    // scale 24 curves would each pay the full interactive density. The
    // square-root falloff keeps the total sample count roughly constant past
    // the knee while leaving small scenes untouched; the settled pass always
    // uses full resolution.
    final stepScale = progressive
        ? _interactiveStepScaleFor(drawableCount)
        : 1.0;
    final nextSamples = <SampledSeries>[
      for (final series in request.spec.series)
        if (!series.visible)
          ..._hiddenSlots(series)
        else if (renderers.rendererFor(series) != null)
          ..._applyDomainPredicate(
            _sampleSeries(
              ctx,
              series,
              request.parameters,
              (d) => diagnostic ??= d,
              stepScale: stepScale,
              buildPois: buildPois,
            ),
            series,
            request.parameters,
          ),
    ];
    final stable = _retainUnchangedSamples(nextSamples);
    return PlotFrame(
      revision: request.revision,
      fittedViewport: fittedViewport,
      series: stable,
      status: diagnostic == null
          ? PlotSampleStatus.complete
          : _hasRenderableContent(stable)
          ? PlotSampleStatus.partial
          : PlotSampleStatus.error,
      diagnostic: diagnostic,
    );
  }

  /// True when [series] contains anything the renderer can draw.
  /// Decides `partial` (something survived) vs `error` (nothing did)
  /// for a frame carrying a diagnostic. Series the sampler never
  /// fails (points, data, bars, …) count as renderable — the source
  /// carries its own geometry.
  static bool _hasRenderableContent(List<SampledSeries> series) {
    for (final s in series) {
      if (!s.source.visible) continue;
      final renderable = switch (s) {
        SampledCurveSeries(curve: final curve) => curve.points.any(
          (p) => p.valid,
        ),
        SampledHeatmapSeries(:final grid) => grid.values.any((v) => v.isFinite),
        SampledVectorFieldSeries(samples: final samples) => samples.isNotEmpty,
        SampledSlopeFieldSeries(
          field: final field,
          trajectories: final trajectories,
        ) =>
          field.isNotEmpty ||
              trajectories.any((c) => c.points.any((p) => p.valid)),
        SampledImplicitSeries(:final grid) => grid.values.isNotEmpty,
        SampledContourSeries(:final grid) => grid.values.isNotEmpty,
        _ => true,
      };
      if (renderable) return true;
    }
    return false;
  }

  List<SampledSeries> _retainUnchangedSamples(List<SampledSeries> next) {
    final previous = _retainedSamples;
    final stable = <SampledSeries>[];
    for (var i = 0; i < next.length; i++) {
      final prev = i < previous.length ? previous[i] : null;
      final cur = next[i];
      final unchanged =
          prev != null &&
          prev.runtimeType == cur.runtimeType &&
          identical(prev.source, cur.source) &&
          (SeriesRendererRegistry.rendererFor(cur.source) != null ||
              cur is SampledRawSeries ||
              cur is SampledHiddenSeries) &&
          (prev == cur ||
              (prev is SampledSlopeFieldSeries &&
                  cur is SampledSlopeFieldSeries &&
                  _sameSlopeField(prev, cur)));
      if (unchanged) {
        stable.add(prev);
      } else {
        stable.add(cur);
      }
    }
    _retainedSamples = List.unmodifiable(stable);
    return _retainedSamples;
  }

  /// Structural equality for freshly sampled slope-field geometry.
  /// [SampledCurve] has identity equality, so `SampledSlopeFieldSeries.props`
  /// (which holds `List<SampledCurve>`) can never report two separate frames
  /// as equal even when every arrow and trajectory point is unchanged.
  static bool _sameSlopeField(
    SampledSlopeFieldSeries a,
    SampledSlopeFieldSeries b,
  ) {
    if (identical(a, b)) return true;
    if (a.field.length != b.field.length) return false;
    for (var i = 0; i < a.field.length; i++) {
      if (a.field[i] != b.field[i]) return false;
    }
    if (a.trajectories.length != b.trajectories.length) return false;
    for (var i = 0; i < a.trajectories.length; i++) {
      final x = a.trajectories[i];
      final y = b.trajectories[i];
      if (identical(x, y)) continue;
      if (!_samePoints(x.points, y.points) ||
          !_sameInts(x.segmentStarts, y.segmentStarts) ||
          !_samePoints(x.pois, y.pois)) {
        return false;
      }
    }
    return true;
  }

  static bool _samePoints(List<SampledPoint> a, List<SampledPoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final p = a[i];
      final q = b[i];
      if (identical(p, q)) continue;
      if (p.valid != q.valid ||
          p.poiKind != q.poiKind ||
          !_sameDouble(p.x, q.x) ||
          !_sameDouble(p.y, q.y)) {
        return false;
      }
    }
    return true;
  }

  static bool _sameInts(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _sameDouble(double a, double b) => a == b || (a.isNaN && b.isNaN);
}
