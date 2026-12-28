import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/touch_target.dart';
import '../../style/plot_overlay_position.dart';
import '../../rendering/plot_render_context.dart';
import '../../core/text_direction.dart';
import '../../l10n/plot_localizations.dart';
import '../../frame/poi_hit.dart';
import 'overlay_button.dart';
import 'overlay_chrome.dart';
import 'plot_overlay.dart';
import 'positioned_overlay.dart';

/// Transient detail card shown when the user taps a labeled
/// point-of-interest on a sampled curve.
///
/// Use [PoiDetailCardOverlay] in the plot's overlays list to mount this card
/// inside a [PositionedOverlay] synced with `controller.signals.activePoi`.
///
/// ```dart sketch
/// PoiDetailCard(
///   view: plot.view,
///   poi: plot.activePoi.value,
///   onDismiss: plot.clearPoiSelection,
/// )
/// ```
class PoiDetailCard extends StatelessWidget {
  /// The view that the plot shows. It writes the coordinates.
  final PlotRenderContext view;

  /// The selected POI. Required — the card renders an empty
  /// frame when `null`.
  final PoiHit? poi;

  /// Called when the user dismisses the card. The plot clears
  /// the POI selection in response.
  final VoidCallback onDismiss;

  /// Creates a detail card for the currently selected [poi]. The
  /// card hides itself when [poi] is null; [onDismiss] is invoked
  /// when the user clears the selection.
  const PoiDetailCard({
    super.key,
    required this.view,
    required this.poi,
    required this.onDismiss,
  });

  /// Builds the card styled from the theme of the plot.
  @override
  Widget build(BuildContext context) {
    final hit = poi;
    if (hit == null) return const SizedBox.shrink();
    final loc = PlotLocalizations.of(context);
    final plotTheme = view.config.theme;
    final kind = hit.point.poiKind;
    if (kind == null) return const SizedBox.shrink();
    final kindLabel = loc.poiKindLabel(kind);
    final coordinateText = view.formatPoint(
      hit.point.x,
      hit.point.y,
      side: hit.series.yAxis,
    );
    final seriesLabel = hit.series.label;
    final primaryText = plotTheme.legendTextColor;
    final secondaryText =
        plotTheme.coordinateReadout.labelStyle?.color ??
        plotTheme.helpOverlay.headerIconColor;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: '${loc.poiDetailTitle}: $kindLabel',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {}, // Eat taps on the card so they don't dismiss it.
        child: Container(
          constraints: const BoxConstraints(maxWidth: 240),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: plotTheme.legend.backgroundColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: plotTheme.legend.borderColor),
            boxShadow: shadcnOverlayShadows(
              plotTheme.legend.backgroundColor,
              elevated: true,
            ),
          ),
          // Large text or a small plot leaves less room than the card needs.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        kindLabel,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OverlayCloseButton(
                      label: loc.closeButton,
                      size: math.max(24, minTouchTarget),
                      iconSize: 14,
                      iconColor: plotTheme.helpOverlay.closeButtonColor,
                      surfaceColor: plotTheme.legend.backgroundColor,
                      focusColor: plotTheme.focusColor,
                      onPressed: onDismiss,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  coordinateText,
                  textDirection: textDirectionOf(coordinateText),
                  style: TextStyle(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                ),
                if (seriesLabel != null && seriesLabel.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    loc.poiSeriesLine(seriesLabel),
                    textDirection: textDirectionOf(seriesLabel),
                    style: TextStyle(fontSize: 11, color: secondaryText),
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  height: 1,
                  width: double.infinity,
                  color: plotTheme.legend.borderColor,
                ),
                const SizedBox(height: 6),
                Text(
                  loc.poiDetailDismissHint,
                  style: TextStyle(fontSize: 10, color: secondaryText),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a [PoiDetailCard] for the point of interest that the reader selected.
///
/// ```dart
/// Plot(spec: spec, overlays: const [PoiDetailCardOverlay()])
/// ```
final class PoiDetailCardOverlay extends PlotOverlay {
  /// Creates the overlay with the card at [position].
  const PoiDetailCardOverlay({
    this.position = const PlotOverlayPosition.anchored(
      alignment: Alignment.topLeft,
      margin: EdgeInsets.all(12),
    ),
  });

  /// Where the card is.
  final PlotOverlayPosition position;

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) =>
      PositionedOverlay(
        position: position,
        inset: plot.config.padding,
        child: ListenableBuilder(
          listenable: plot.activePoi,
          builder: (context, _) => PoiDetailCard(
            view: plot.view,
            poi: plot.activePoi.value,
            onDismiss: plot.clearPoiSelection,
          ),
        ),
      );
}
