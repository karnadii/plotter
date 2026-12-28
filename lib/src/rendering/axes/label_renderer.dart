import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../drawing/halo_text.dart';
import '../../config/axis_style.dart';
import '../../config/plot_grid.dart';
import '../../config/scale_spec.dart';
import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../core/grid_spacing_calculator.dart';
import '../../core/label_layout_cache.dart';
import 'axis_ticks.dart';
import '../plot_render_context.dart';
part 'label_renderer_axis_part.dart';

/// A tick label with its place on the canvas.
final class PlacedTickLabel {
  /// Creates a label for the tick at [value] on [axis].
  const PlacedTickLabel(this.axis, this.value, this.painter, this.offset);

  /// Axis that the label belongs to.
  final PlotAxis axis;

  /// World value of the tick.
  final double value;

  /// Laid-out text.
  final TextPainter painter;

  /// Top-left corner on the canvas.
  final Offset offset;

  /// Text that the label shows.
  String get text => painter.plainText;

  /// Space that the label covers on the canvas.
  Rect get bounds => offset & painter.size;
}

/// Paints the tick marks and tick labels of the X axis, the left Y axis and
/// the optional right Y axis.
///
/// [AxisTicks] decides where ticks go; this class only draws them. Labels keep
/// clear of each other, move inward at the edges of the canvas, and use the
/// theme's padding when it leaves room for them outside the plot area.
abstract final class LabelRenderer {
  /// Paints every tick mark and tick label that [ctx] shows.
  static void drawLabels(Canvas canvas, PlotRenderContext ctx) =>
      _drawLabelsImpl(canvas, ctx);

  /// The tick labels that [drawLabels] paints for [ctx], and where.
  static List<PlacedTickLabel> placeLabels(PlotRenderContext ctx) =>
      _placeLabels(ctx);

  /// Text style of the tick labels on an axis with [style].
  ///
  /// [AxisStyle.tickLabelStyle] is merged over the theme's tick label style.
  /// A color comes from the axis before the theme.
  static TextStyle tickLabelStyle(PlotRenderContext ctx, AxisStyle style) {
    final theme = ctx.config.theme;
    return ctx.config.textStyle(
      style: (theme.tickLabelStyle ?? const TextStyle()).merge(
        TextStyle(color: style.color).merge(style.tickLabelStyle),
      ),
    );
  }
}
