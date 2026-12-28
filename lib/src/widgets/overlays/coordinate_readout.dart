import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../rendering/pan_zoom.dart';
import '../../rendering/grid/grid_renderer.dart';
import '../../rendering/resolved_config.dart';
import '../../core/enums.dart';
import '../../core/text_direction.dart';
import '../../l10n/plot_localizations.dart';
import '../../rendering/interfaces/series_renderer.dart';
import '../../rendering/plot_render_context.dart';
import 'overlay_chrome.dart';
import 'skip_opacity.dart';

/// Bottom-left readout of the world-space coordinate under the mouse cursor.
///
/// Hidden when [mousePosition] is `null` (mouse has left the plot) or when
/// `CoordinateReadoutStyle.showReadout` is `false`.
class CoordinateReadout extends StatelessWidget {
  /// Resolved plot config for reading style and viewport bounds.
  final ResolvedConfig config;

  /// Current pan/zoom state — read once per build.
  final PanZoom panZoom;

  /// Pre-built render context shared with sibling overlay painters.
  final PlotRenderContext ctx;

  /// Mouse cursor position in canvas coordinates, or `null` when the mouse has
  /// left the plot.
  final Offset? mousePosition;

  /// Whether the mouse is over the plot area.
  final bool isMouseOver;

  /// Snap result of the nearest curve point, if snapped.
  final SnapResult? snapResult;

  /// Creates a coordinate readout bound to [config], [panZoom], and [ctx].
  const CoordinateReadout({
    super.key,
    required this.config,
    required this.panZoom,
    required this.ctx,
    required this.mousePosition,
    required this.isMouseOver,
    this.snapResult,
  });

  @override
  Widget build(BuildContext context) {
    final style = config.theme;
    final readoutStyle = style.coordinateReadout;
    if (!readoutStyle.showReadout) return const SizedBox.shrink();

    final displayCoords = _getCoordinates();
    final showReadout = isMouseOver && displayCoords != null;

    final labelStyle =
        readoutStyle.labelStyle ??
        TextStyle(
          color: style.axisColor.withValues(alpha: 0.72),
          fontSize: 11,
          fontWeight: FontWeight.w500,
        );
    final valueStyle =
        (readoutStyle.valueStyle ??
                TextStyle(
                  color: style.legendTextColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ))
            .copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]);

    final loc = PlotLocalizations.of(context);
    final halfGap = readoutStyle.itemSpacing / 2;
    final divider = Padding(
      padding: EdgeInsets.symmetric(horizontal: halfGap),
      child: Container(width: 1, height: 12, color: readoutStyle.borderColor),
    );
    final snapDotColor = snapResult != null
        ? (snapResult!.series.style?.color ??
              config.resolveSeriesColors(1).firstOrNull ??
              valueStyle.color ??
              style.axisColor)
        : null;

    // Also in an app that runs from right to left, `-1.5` isn't `1.5-`.
    Widget number(String text) =>
        Text(text, style: valueStyle, textDirection: textDirectionOf(text));

    final container = Container(
      padding: readoutStyle.padding,
      decoration: BoxDecoration(
        color: readoutStyle.backgroundColor,
        border: Border.all(
          color: readoutStyle.borderColor,
          width: readoutStyle.borderWidth,
        ),
        borderRadius: BorderRadius.circular(readoutStyle.borderRadius),
        boxShadow: shadcnOverlayShadows(readoutStyle.backgroundColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (snapDotColor != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: snapDotColor,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: readoutStyle.labelValueSpacing + 1),
          ],
          // X/Y are math axis identifiers, universal across locales. Not a UI
          // string; intentionally kept invariant.
          Text('X', style: labelStyle),
          SizedBox(width: readoutStyle.labelValueSpacing),
          number(displayCoords == null ? '' : ctx.formatX(displayCoords.x)),
          divider,
          Text('Y', style: labelStyle),
          SizedBox(width: readoutStyle.labelValueSpacing),
          number(
            displayCoords == null
                ? ''
                : ctx.formatY(
                    displayCoords.y,
                    side: snapResult?.series.yAxis ?? YAxisSide.left,
                  ),
          ),
          if (panZoom.zoom != 1.0) ...[
            divider,
            Text(loc.zoomLabel, style: labelStyle),
            SizedBox(width: readoutStyle.labelValueSpacing),
            number(loc.localizeNumber('${panZoom.zoom.toStringAsFixed(1)}x')),
          ],
        ],
      ),
    );
    if (!showReadout) return const SizedBox.shrink();
    return skipOpacityWhenOpaque(
      opacity: readoutStyle.opacity,
      child: container,
    );
  }

  ({double x, double y})? _getCoordinates() {
    final pointer = mousePosition;
    if (pointer == null) return null;
    if (snapResult case final snap?) return (x: snap.x, y: snap.y);
    final world = ctx.canvasToWorld(pointer);
    final shown = config.interaction.enableSnapToGrid
        ? GridPoints(ctx).nearest(world) ?? world
        : world;
    return (x: shown.dx, y: shown.dy);
  }
}
