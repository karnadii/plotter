import 'package:material_ui/material_ui.dart';

import '../../core/text_direction.dart';
import '../../core/plot_number_formatter.dart';
import '../../frame/plot_frame.dart';
import '../../rendering/drawing/legend_sample.dart';
import '../../rendering/resolved_config.dart';
import '../../series/plot_series.dart';
import '../../style/legend_style.dart';
import '../covered_areas.dart';
import 'legend_row.dart';
import 'overlay_chrome.dart';
import 'skip_opacity.dart';

/// Renders the label of a single series in the legend.
///
/// The host supplies one of these to `Plot.legendLabelBuilder`;
/// the legend calls it instead of `Text(series.label)` when
/// non-null. Use this to plug a custom renderer into the
/// legend — typically a LaTeX widget (same pattern as
/// `LatexBuilder` for `LatexAnnotation`), but any `Widget`
/// works.
typedef LegendLabelBuilder = Widget Function(
  BuildContext context,
  PlotSeries series,
  String label,
);

/// Top-right list of all series with their colors and labels.
///
/// Tapping a row selects that series, or takes it out of the
/// selection. Hides itself when
/// [LegendStyle.showLegend] is `false`. Also renders a color
/// scale bar for every `HeatmapSeries` when
/// [LegendStyle.showColorScale] is `true` (the default).
class ExpressionLegend extends StatelessWidget {
  /// Resolved plot config for reading style and color palette.
  final ResolvedConfig config;

  /// All series to display in the legend.
  final List<PlotSeries> series;

  /// The selected series, whose rows are marked.
  final List<PlotSeries> selectedSeries;

  /// Alpha multiplier applied to non-selected series entries
  /// when a series is selected.
  final double nonSelectedAlpha;

  /// The series that the others are dimmed for. While they come back after a
  /// selection these are still the last ones.
  final List<PlotSeries> highlightedSeries;

  /// Called when a series row is tapped. With null, the rows are no buttons.
  final void Function(PlotSeries)? onSeriesTap;

  /// Optional sampled frame. When provided, the heatmap color
  /// scale uses the auto-scaled computed range instead of the
  /// static `minZ` / `maxZ` defaults.
  final PlotFrame? frame;

  /// Optional builder that replaces the default `Text(series.label)`
  /// for each legend row. Use this to render LaTeX (via
  /// `flutter_math_fork`) or any other widget
  /// while keeping the legend's swatch, tap-to-dim, and color-scale
  /// behavior. When `null`, the legend uses a plain `Text` widget
  /// with the legend's `textStyle`.
  final LegendLabelBuilder? labelBuilder;

  /// Creates a legend listing [series], highlighting [selectedSeries]
  /// when present. [frame] supplies live auto-scaled ranges for any
  /// heatmap/vector-field color bars; [labelBuilder] replaces the
  /// default `Text` per row when non-null.
  const ExpressionLegend({
    super.key,
    required this.config,
    required this.series,
    this.selectedSeries = const [],
    required this.nonSelectedAlpha,
    this.highlightedSeries = const [],
    this.onSeriesTap,
    this.frame,
    this.labelBuilder,
  });

  /// Builds the legend (or empty) — hides when `showLegend` is false.
  @override
  Widget build(BuildContext context) {
    final legendStyle = config.theme.legend;
    final listed = series.where((s) => s.showInLegend && s.visible);
    if (!legendStyle.showLegend || listed.isEmpty) {
      return const SizedBox.shrink();
    }
    // A color scale takes about as much room as a row.
    final scales = !legendStyle.showColorScale
        ? 0
        : listed
              .where((s) => s is HeatmapSeries || s is VectorFieldSeries)
              .length;
    final rows = listed.length + scales;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = Size(
          constraints.maxWidth * legendStyle.maxExtent.width,
          constraints.maxHeight * legendStyle.maxExtent.height,
        );
        final rowHeight = LegendRow.heightFor(
          rows,
          room.height -
              legendStyle.padding.vertical -
              2 * legendStyle.borderWidth,
        );
        return ConstrainedBox(
          constraints: BoxConstraints.loose(room),
          child: CoversCanvas(child: _panel(context, rowHeight)),
        );
      },
    );
  }

  Widget _panel(BuildContext context, double rowHeight) {
    final style = config.theme;
    final legendStyle = style.legend;
    final colors = config.resolveSeriesColors(series.length);

    final defaultColor = style.legendTextColor;

    final baseTextStyle =
        (legendStyle.textStyle ??
                const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))
            .copyWith(color: legendStyle.textStyle?.color ?? defaultColor);

    final onSeriesTap = this.onSeriesTap;
    final sampleWidth = legendSampleWidth(
      series.where((s) => s.showInLegend && s.visible),
      legendStyle,
    );
    final entries = <Widget>[];
    for (int i = 0; i < series.length; i++) {
      final s = series[i];
      if (!s.showInLegend || !s.visible) continue;
      var color = s.style?.color ?? colors[i];
      // Same rule as the painter and the toggle: `PlotSeries.sameSeriesAs`.
      if (highlightedSeries.isNotEmpty &&
          !highlightedSeries.any(s.sameSeriesAs)) {
        color = color.withValues(alpha: color.a * nonSelectedAlpha);
      }
      final labelText = config.localizations.seriesName(s, i);
      final labelWidget =
          labelBuilder?.call(context, s, labelText) ??
          Text(
            labelText,
            textDirection: textDirectionOf(labelText),
            style: baseTextStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
      entries.add(
        LegendRow(
          series: s,
          color: color,
          sampleWidth: sampleWidth,
          height: rowHeight,
          name: labelText,
          label: labelWidget,
          theme: style,
          isSelected: selectedSeries.any(s.sameSeriesAs),
          onTap: onSeriesTap == null ? null : () => onSeriesTap(s),
        ),
      );

      if (!legendStyle.showColorScale) continue;
      if (legendScaleOf(s, frame) case final scale?) {
        entries.add(_gradientBar(scale, baseTextStyle));
      }
    }

    final container = GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Takes only the taps, so that a drag from here still moves the plot.
      // It is nothing that a screen reader should offer.
      excludeFromSemantics: true,
      onTapDown: (_) {},
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: legendStyle.backgroundColor,
          border: Border.all(
            color: legendStyle.borderColor,
            width: legendStyle.borderWidth,
          ),
          borderRadius: BorderRadius.circular(legendStyle.borderRadius),
          boxShadow: shadcnOverlayShadows(legendStyle.backgroundColor),
        ),
        child: SingleChildScrollView(
          padding: legendStyle.padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: entries,
          ),
        ),
      ),
    );
    // Opacity uses saveLayer under the hood, which is GPU-expensive
    // for tiny overlays. Skip the widget when the requested opacity
    // is 1.0 (the common case) so we avoid the layer allocation.
    return skipOpacityWhenOpaque(
      opacity: legendStyle.opacity,
      // Tab goes through the rows before it leaves them.
      child: FocusTraversalGroup(child: container),
    );
  }

  String _number(double value) =>
      config.localizations.localizeNumber(PlotNumberFormatter.format(value));

  // Small to large runs from left to right, like the axis below it.
  Widget _gradientBar(LegendColorScale scale, TextStyle textStyle) {
    final scaleTextStyle = textStyle.copyWith(
      fontSize: 10,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      child: SizedBox(
        width: legendScaleWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: scale.colors),
                border: Border.all(color: config.theme.legend.borderColor),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 2),
            Row(
              textDirection: TextDirection.ltr,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final label in [_number(scale.min), _number(scale.max)])
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        textDirection: textDirectionOf(label),
                        style: scaleTextStyle,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
