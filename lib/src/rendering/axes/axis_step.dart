import '../../config/axis_style.dart';
import '../../config/plot_chrome_config.dart';
import '../../core/date_ticks.dart';
import '../../core/enums.dart';
import '../../core/grid_spacing_calculator.dart';

/// Major step for a linear axis that shows [range] world units over [length]
/// logical pixels, in a plot area whose shorter side is [shortestSide].
///
/// An explicit [AxisStyle.step] wins. Otherwise the density comes from
/// [chrome] and the step is rounded to what reads well on the axis: a multiple
/// of π, a calendar unit, or a value of the step ladder.
double resolveAxisStep(
  PlotChromeConfig chrome,
  AxisStyle style,
  AxisType type,
  double range,
  double length,
  double shortestSide,
) {
  final explicit = style.step;
  if (explicit != null) return explicit;
  if (!(range > 0 && range.isFinite && length > 0 && length.isFinite)) return 1;
  final gap = shortestSide < chrome.smallCanvasThreshold
      ? chrome.smallCanvasGap
      : chrome.targetPixelGap;
  final target = gap / length * range;
  if (type == AxisType.dateTime) {
    return DateTickStep.forTarget(target).milliseconds;
  }
  final decimal = chrome.stepResolver.resolve(target).major;
  if (!style.usePiLabels) return decimal;
  return GridSpacingCalculator.calculatePiSpacing(
    target,
    fallbackDecimal: decimal,
  );
}
