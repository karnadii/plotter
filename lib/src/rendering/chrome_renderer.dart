import 'dart:ui' show Canvas;

import 'plot_render_context.dart';

/// Contract for a replaceable chrome pass (2.1 extension surface).
///
/// The built-in painters remain internal; implement this interface to supply
/// a custom grid/axes/label pass with `PlotRenderers.withChrome`.
abstract class ChromeRenderer {
  /// Creates a chrome pass renderer.
  const ChromeRenderer();

  /// Paints one chrome pass into [canvas] using [context].
  void render(Canvas canvas, PlotRenderContext context);
}
