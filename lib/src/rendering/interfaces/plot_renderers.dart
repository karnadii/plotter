import 'package:equatable/equatable.dart';

import '../../annotation/plot_annotation.dart';
import '../../core/enums.dart';
import '../annotations/annotation_painter.dart';
import '../chrome_renderer.dart';
import 'series_renderer.dart';

/// Per-plot overrides for series, annotation, and chrome rendering.
///
/// The maps here layer *on top of* the built-in dispatch tables — an entry
/// overrides only its key type or [ChromeLayer], leaving every other built-in
/// type untouched. Pass to `Plot(renderers: ...)`, or override built-in
/// series rendering on one plot without modifying the package.
///
/// Use [withSeries], [withAnnotation], and [withChrome] for a fluent,
/// type-safe builder style.
final class PlotRenderers extends Equatable {
  /// Creates an immutable snapshot of per-plot renderer overrides.
  PlotRenderers({
    Map<Type, SeriesRenderer> series = const {},
    Map<Type, AnnotationPainter> annotations = const {},
    Map<ChromeLayer, ChromeRenderer> chrome = const {},
  }) : this._(series: series, annotations: annotations, chrome: chrome);

  /// Uses all built-in renderers without custom overrides.
  const PlotRenderers.empty()
    : series = const {},
      annotations = const {},
      chrome = const {},
      _annotationEqualityTokens = null;

  PlotRenderers._({
    required Map<Type, SeriesRenderer> series,
    required Map<Type, AnnotationPainter> annotations,
    required Map<ChromeLayer, ChromeRenderer> chrome,
    Map<Type, Object>? annotationEqualityTokens,
  }) : series = Map.unmodifiable(series),
       annotations = Map.unmodifiable(annotations),
       chrome = Map.unmodifiable(chrome),
       _annotationEqualityTokens = annotationEqualityTokens == null
           ? null
           : Map.unmodifiable(annotationEqualityTokens);

  /// Series renderer overrides keyed by concrete `PlotSeries` subtype (for
  /// example, `FunctionSeries`) or custom `SampledSeries` subtype.
  final Map<Type, SeriesRenderer> series;

  /// Annotation painter overrides keyed by concrete [PlotAnnotation] subtype.
  /// Use [withAnnotation] to register a painter for a specific subtype safely.
  final Map<Type, AnnotationPainter> annotations;

  /// Chrome pass overrides keyed by [ChromeLayer]. Use [withChrome] to
  /// register one. The title and polar angle labels are not replaceable.
  final Map<ChromeLayer, ChromeRenderer> chrome;

  // Equality token per annotation subtype: `withAnnotation<T>()` stores the
  // original caller `AnnotationPainter<T>` alongside the wrapped adapter so
  // equivalent `PlotRenderers` values remain equal under `Equatable`.
  final Map<Type, Object>? _annotationEqualityTokens;

  /// Returns a copy with [renderer] registered for series subtype [T].
  PlotRenderers withSeries<T extends Object>(SeriesRenderer renderer) =>
      PlotRenderers._(
        series: <Type, SeriesRenderer>{...series, T: renderer},
        annotations: annotations,
        chrome: chrome,
        annotationEqualityTokens: _annotationEqualityTokens,
      );

  /// Returns a copy with a typed painter registered for annotation subtype [T].
  PlotRenderers withAnnotation<T extends PlotAnnotation>(
    AnnotationPainter<T> painter,
  ) => PlotRenderers._(
    series: series,
    annotations: <Type, AnnotationPainter>{
      ...annotations,
      T: (canvas, ctx, annotation) => painter(canvas, ctx, annotation as T),
    },
    chrome: chrome,
    annotationEqualityTokens: <Type, Object>{
      ...(_annotationEqualityTokens ?? annotations),
      T: painter,
    },
  );

  /// Returns a copy with [renderer] replacing [layer].
  PlotRenderers withChrome(ChromeLayer layer, ChromeRenderer renderer) =>
      PlotRenderers._(
        series: series,
        annotations: annotations,
        chrome: <ChromeLayer, ChromeRenderer>{...chrome, layer: renderer},
        annotationEqualityTokens: _annotationEqualityTokens,
      );

  @override
  List<Object?> get props => [
    series,
    _annotationEqualityTokens ?? annotations,
    chrome,
  ];
}
