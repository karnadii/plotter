import 'dart:ui' show Canvas;

import '../core/enums.dart';
import 'axes/axes_renderer.dart';
import 'chrome_renderer.dart';
import 'grid/grid_renderer.dart';
import 'axes/label_renderer.dart';
import 'plot_render_context.dart';

/// The built-in pass for each [ChromeLayer].
const Map<ChromeLayer, ChromeRenderer> builtInChromeRenderers =
    <ChromeLayer, ChromeRenderer>{
      ChromeLayer.grid: GridChromeRenderer(),
      ChromeLayer.axes: AxisChromeRenderer(),
      ChromeLayer.labels: LabelChromeRenderer(),
    };

/// Default grid pass backed by [GridRenderer.drawGrid].
class GridChromeRenderer extends ChromeRenderer {
  /// Creates the default grid renderer.
  const GridChromeRenderer();

  @override
  void render(Canvas canvas, PlotRenderContext context) =>
      GridRenderer.drawGrid(canvas, context);
}

/// Default axes pass backed by [AxesRenderer.drawAxesLines].
class AxisChromeRenderer extends ChromeRenderer {
  /// Creates the default axes renderer.
  const AxisChromeRenderer();

  @override
  void render(Canvas canvas, PlotRenderContext context) =>
      AxesRenderer.drawAxesLines(canvas, context);
}

/// Default label pass backed by [LabelRenderer.drawLabels].
class LabelChromeRenderer extends ChromeRenderer {
  /// Creates the default label renderer.
  const LabelChromeRenderer();

  @override
  void render(Canvas canvas, PlotRenderContext context) =>
      LabelRenderer.drawLabels(canvas, context);
}
