// The host-defined annotation painter signature. Built-in annotations keep
// their dedicated canvas path; a custom kind is drawn by the painter registered
// for it in the plot's `PlotRenderers.withAnnotation`.

import 'package:material_ui/material_ui.dart';

import '../../annotation/plot_annotation.dart';
import '../plot_render_context.dart';

/// Paints one host-defined annotation onto the canvas.
///
/// Register one per plot with `PlotRenderers.withAnnotation`.
typedef AnnotationPainter<T extends PlotAnnotation> = void Function(
  Canvas canvas,
  PlotRenderContext ctx,
  T annotation,
);
