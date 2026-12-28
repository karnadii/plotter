import '../../core/enums.dart';
import '../drawing/halo_text.dart';
import '../../core/guards.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../config/plot_grid.dart';
import '../../core/grid_spacing_calculator.dart';
import '../../core/viewport_range.dart';
import '../../core/constants.dart';
import '../../core/plot_math.dart';
import '../../core/plot_number_formatter.dart';
import '../../core/transforms.dart';
import '../painters/paint_cache.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../../core/label_layout_cache.dart';
import '../axes/axis_ticks.dart';
import '../axes/label_renderer.dart';
import 'polar_label_placer.dart';
import '../../config/opacity_layers.dart';

part 'cartesian_grid_renderer.dart';
part 'grid_points.dart';
part 'specialty_grid_renderer.dart';
part 'log_grid_renderer.dart';
part 'polar_grid_renderer.dart';

/// Opacity layer used when applying a [PlotChromeConfig].
enum _GridLayerKind { major, minor, subMinor }

const double _minPixelGap = 2.0;
const double _labelGap = 4.0;
const Color _fallbackGridColor = Color(0xFF71717A);

/// Paints the grid lines, polar rings/rays, and minor / sub-minor
/// gridlines underneath everything else.
///
/// Stateless; takes the resolved [PlotRenderContext] and a [Canvas] and
/// draws in the same world units as the rest of the plot. Layout-specific
/// drawing lives in the `*_grid_renderer.dart` parts of this library.
class GridRenderer {
  /// Dispatches exhaustively over [PlotGrid].
  static void drawGrid(Canvas canvas, PlotRenderContext ctx) {
    switch (gridFor(ctx)) {
      case NoGrid():
        return;
      case final CartesianGrid cartesian:
        _drawCartesianGrid(canvas, ctx, cartesian);
      case final PolarGrid polar:
        _drawPolarGrid(canvas, ctx, polar);
      case final DotGrid dots:
        _drawDotsGrid(canvas, ctx, dots);
      case final IsometricGrid iso:
        _drawIsometricGrid(canvas, ctx, iso);
    }
  }

  /// The grid that [ctx] can show.
  ///
  /// Rings, spokes and 30° lines describe equal units on both axes, which a
  /// logarithmic axis does not have. Such a plot gets a cartesian grid in the
  /// same colors and widths instead of lines that match no value.
  static PlotGrid gridFor(PlotRenderContext ctx) {
    final scale = ctx.config.scale;
    if (scale.xScale == ScaleType.linear && scale.yScale == ScaleType.linear) {
      return ctx.config.grid;
    }
    return switch (ctx.config.grid) {
      final PolarGrid g => CartesianGrid(
        color: g.color,
        lineWidth: g.lineWidth,
        lineStyle: g.lineStyle,
        showMinor: g.showMinor,
        minorColor: g.minorColor,
        minorLineWidth: g.minorLineWidth,
      ),
      final IsometricGrid g => CartesianGrid(
        color: g.color,
        lineWidth: g.lineWidth,
        lineStyle: g.lineStyle,
        showMinor: g.showMinor,
        minorColor: g.minorColor,
        minorLineWidth: g.minorLineWidth,
      ),
      final grid => grid,
    };
  }

  /// Draws polar angle labels. Called after axis lines for correct z-order.
  static void drawPolarAngleLabels(Canvas canvas, PlotRenderContext ctx) {
    final grid = gridFor(ctx);
    if (grid is! PolarGrid || !grid.showAngleLabels) return;
    final double centerX = ctx.mapX(0);
    final double centerY = ctx.mapY(0);
    final double pixelsPerUnit = polarPixelsPerUnit(ctx);
    final double visiblePixelRadius = _polarVisibleRadius(
      ctx,
      centerX,
      centerY,
    );
    final double radialSpacing = polarRadialSpacing(ctx, pixelsPerUnit);
    _drawPolarAngleLabels(
      canvas,
      ctx,
      grid,
      centerX,
      centerY,
      visiblePixelRadius,
      radialSpacing,
      pixelsPerUnit,
    );
  }
}
