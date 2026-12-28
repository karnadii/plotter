import 'package:material_ui/material_ui.dart';

import '../../core/touch_target.dart';
import '../../rendering/drawing/legend_sample.dart';
import '../../series/plot_series.dart';
import '../../style/legend_style.dart';
import '../../style/plot_theme.dart';
import 'overlay_button.dart';
import 'overlay_chrome.dart';

/// One series in the legend: a sample of how it looks, and its name.
class LegendRow extends StatelessWidget {
  /// Creates the row of [series].
  const LegendRow({
    super.key,
    required this.series,
    required this.color,
    required this.sampleWidth,
    required this.height,
    required this.name,
    required this.label,
    required this.theme,
    required this.isSelected,
    required this.onTap,
  });

  /// The series that the row is about.
  final PlotSeries series;

  /// Its color, faded while another series is selected.
  final Color color;

  /// The width of the samples in this legend, so that the names line up.
  final double sampleWidth;

  /// The least height of a row that can be tapped.
  final double height;

  /// The name for a screen reader.
  final String name;

  /// The name on the screen.
  final Widget label;

  /// The look of the plot.
  final PlotTheme theme;

  /// Whether the series is the selected one.
  final bool isSelected;

  /// What a tap does. A legend that only shows something has null here.
  final VoidCallback? onTap;

  /// The height of a row in a legend with [room] for all [rows]: enough for a
  /// finger, or less when the last ones would be out of sight then.
  ///
  /// It is less than a button's, as the curve itself can be tapped as well.
  static double heightFor(int rows, double room) =>
      minTouchTarget > 0 ? (room / rows).clamp(24.0, 36.0) : 24;

  @override
  Widget build(BuildContext context) {
    final style = theme.legend;
    final onTap = this.onTap;
    if (onTap == null) {
      return Semantics(
        container: true,
        label: name,
        excludeSemantics: true,
        child: _row(style, isMarked: false),
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: OverlayButton(
        label: name,
        onPressed: onTap,
        isSelected: isSelected,
        focusColor: theme.focusColor,
        borderRadius: 5,
        builder: (context, state) =>
            _row(style, isMarked: isSelected || state.isHovered),
      ),
    );
  }

  Widget _row(LegendStyle style, {required bool isMarked}) => AnimatedContainer(
    duration: const Duration(milliseconds: 120),
    padding: EdgeInsets.symmetric(
      horizontal: 4,
      vertical: style.rowVerticalPadding,
    ),
    decoration: BoxDecoration(
      color: isMarked
          ? shadcnMutedSurface(style.backgroundColor)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size(sampleWidth, style.swatchSize),
          painter: _SamplePainter(
            series: series,
            color: color,
            style: style,
            outline: theme.legendTextColor,
          ),
        ),
        SizedBox(width: style.rowSpacing),
        Flexible(child: label),
      ],
    ),
  );
}

/// Draws how a series looks.
class _SamplePainter extends CustomPainter {
  _SamplePainter({
    required this.series,
    required this.color,
    required this.style,
    required this.outline,
  });

  final PlotSeries series;
  final Color color;
  final LegendStyle style;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) => paintLegendSample(
    canvas,
    Offset.zero & size,
    series,
    color,
    style,
    outline: outline,
  );

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.color != color ||
      old.style != style ||
      old.outline != outline ||
      old.series != series;
}
