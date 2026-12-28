import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/label_layout_cache.dart';
import '../../series/plot_series.dart';
import 'geometry_helpers.dart';
import 'halo_text.dart';
import '../plot_render_context.dart';

/// Writes the label of [series] next to its [outline] when it asks for one.
///
/// An open outline gets it on the upper side, at [along] of the way from the
/// left to the right end of the part inside the plot. A closed one, which goes
/// around [center], gets it outside its upper right corner.
void paintShapeLabel(
  Canvas canvas,
  PlotRenderContext ctx,
  ShapeSeries series,
  Color color,
  List<Offset> outline, {
  double along = 0.5,
  Offset? center,
}) {
  final text = series.label;
  if (!series.showLabel || text == null || text.isEmpty) return;
  final area = ctx.dataRect;
  final visible = [
    for (var i = 1; i < outline.length; i++)
      ?_clip(outline[i - 1], outline[i], area),
  ];
  if (visible.isEmpty) return;

  final Offset at;
  Offset out;
  if (center != null) {
    at = visible
        .expand((piece) => [piece.$1, piece.$2])
        .reduce((a, b) => b.dx - b.dy > a.dx - a.dy ? b : a);
    out = at - center;
  } else {
    final (point, direction) = _pointAlong(visible, along);
    at = point;
    out = Offset(direction.dy, -direction.dx);
    if (out.dy > 0 || (out.dy == 0 && out.dx < 0)) out = -out;
  }
  paintShapeText(canvas, ctx, series, color, text, at, out);
}

/// Writes [text] in the color of [series] just off [at], on the side to which
/// [out] points, and inside the plot.
void paintShapeText(
  Canvas canvas,
  PlotRenderContext ctx,
  PlotSeries series,
  Color color,
  String text,
  Offset at,
  Offset out,
) {
  final opacity = series.style?.opacity ?? 1.0;
  if (!opacity.isFinite || opacity <= 0 || !at.isFinite) return;
  final label = LabelLayoutCache.instance.acquire(
    text,
    ctx.config.textStyle(
      color: PlotConstants.applyOpacity(color, opacity),
      fontSize: 12,
    ),
  );
  final side = out.distance > 0 ? out / out.distance : const Offset(0, -1);
  final half = Offset(label.width / 2, label.height / 2);
  final reach = side.dx.abs() * half.dx + side.dy.abs() * half.dy + 4;
  final topLeft = at + side * reach - half;
  final area = ctx.dataRect;
  canvas.save();
  canvas.clipRect(area);
  paintTextWithHalo(
    canvas,
    label,
    Offset(
      topLeft.dx.clamp(
        area.left,
        math.max(area.left, area.right - label.width),
      ),
      topLeft.dy.clamp(
        area.top,
        math.max(area.top, area.bottom - label.height),
      ),
    ),
    ctx.config.theme.backgroundColor,
  );
  canvas.restore();
}

(Offset, Offset)? _clip(Offset a, Offset b, Rect area) {
  final clip = clipLineToWorldRect(a, b - a, area, tMin: 0, tMax: 1);
  return clip == null || clip.tStart >= clip.tEnd
      ? null
      : (a + (b - a) * clip.tStart, a + (b - a) * clip.tEnd);
}

/// The point at [fraction] of the total length of [pieces], and the direction
/// there. The fraction counts from the end that is further to the left.
(Offset, Offset) _pointAlong(List<(Offset, Offset)> pieces, double fraction) {
  var length = 0.0;
  for (final (a, b) in pieces) {
    length += (b - a).distance;
  }
  final goesRight = pieces.last.$2.dx >= pieces.first.$1.dx;
  var left = length * (goesRight ? fraction : 1 - fraction);
  for (final (a, b) in pieces) {
    final size = (b - a).distance;
    if (left <= size) return (a + (b - a) * (left / size), b - a);
    left -= size;
  }
  return (pieces.last.$2, pieces.last.$2 - pieces.last.$1);
}
