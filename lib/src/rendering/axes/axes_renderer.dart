import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../drawing/halo_text.dart';
import '../../config/axis_style.dart';
import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../core/label_layout_cache.dart';
import 'axis_ticks.dart';
import 'label_renderer.dart';
import '../painters/paint_cache.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
part 'axes_renderer_drawing_part.dart';
part 'axes_renderer_ticks_part.dart';

/// Paints the axis spines, their arrowheads and the axis titles.
///
/// Tick marks and tick labels belong to [LabelRenderer].
abstract final class AxesRenderer {
  /// Strokes the X and Y spines, the optional right Y spine, and the
  /// arrowheads at their ends.
  ///
  /// A spine follows zero while zero is in view and otherwise stays at the
  /// nearest edge of the plot area.
  static void drawAxesLines(Canvas canvas, PlotRenderContext ctx) =>
      _drawAxesLinesImpl(canvas, ctx);

  /// Paints the axis titles set through [AxisStyle.title], away from what is
  /// [covered] where there is room.
  static void drawAxisTitles(
    Canvas canvas,
    PlotRenderContext ctx, {
    List<Rect> covered = const [],
  }) => _drawAxisTitlesImpl(canvas, ctx, covered);
}
