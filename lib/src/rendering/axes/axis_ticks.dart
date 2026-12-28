/// Where the major ticks of one axis go, and which of them can carry a label.
///
/// The grid, the tick marks and the tick labels all read this, so they cannot
/// disagree about where a line belongs.
library;

import 'dart:math' as math;

import '../../config/axis_style.dart';
import '../../core/date_ticks.dart';
import '../../l10n/plot_localizations.dart';
import '../../core/enums.dart';
import '../../core/guards.dart';
import '../../core/plot_number_formatter.dart';
import '../../core/viewport_range.dart';
import 'axis_step.dart';
import 'tick_label_format.dart';
import '../plot_render_context.dart';

/// One of the three axes that a plot can draw.
enum PlotAxis {
  /// Horizontal axis.
  x,

  /// Left vertical axis.
  left,

  /// Optional right vertical axis.
  right,
}

/// A labelled position on an axis.
final class AxisTick {
  /// Creates a tick at [value] that reads [label].
  const AxisTick(this.value, this.label, {this.index});

  /// World value of the tick.
  final double value;

  /// Text that the tick label shows.
  final String label;

  /// Position counted in whole steps from zero, when ticks are evenly spaced.
  /// Thinning by this number keeps the same ticks labelled while panning.
  final int? index;
}

/// Major ticks of one axis for the visible range.
final class AxisTicks {
  const AxisTicks._(this.major, this.labels, this.spacing);

  /// Values that get a major grid line and a full-size tick mark.
  final List<double> major;

  /// Values that may carry a label, in ascending order.
  final List<AxisTick> labels;

  /// World distance between two major ticks on an evenly spaced axis, or
  /// `null` where the distance varies (calendar and logarithmic ticks).
  final double? spacing;

  static const _none = AxisTicks._([], [], null);

  /// Smallest distance in pixels between two major lines. A denser step is
  /// widened instead of filling the plot with a solid block.
  static const double minMajorGap = 4;

  /// Resolves the ticks of [axis] for the range that [ctx] shows.
  static AxisTicks of(PlotRenderContext ctx, PlotAxis axis) {
    final config = ctx.config;
    final isX = axis == PlotAxis.x;
    final range = visibleRange(ctx, axis);
    final length = isX ? ctx.dataRect.width : ctx.dataRect.height;
    if (!length.isFinite || length <= 0) return _none;
    if (!range.range.isFinite || range.range <= 0) return _none;
    final scale = isX ? config.scale.xScale : config.scale.yScale;
    final type = isX ? config.scale.xAxisType : config.scale.yAxisType;
    final style = styleOf(ctx, axis);
    if (style == null) return _none;
    if (scale == ScaleType.logarithmic) {
      return _logTicks(ctx, range, length);
    }
    final step = switch (axis) {
      PlotAxis.x => ctx.xGridSpacing,
      PlotAxis.left => ctx.yGridSpacing,
      PlotAxis.right => resolveAxisStep(
        config.chromeConfig,
        style,
        type,
        range.range,
        length,
        ctx.dataRect.shortestSide,
      ),
    };
    if (!isUsableSpacing(step)) return _none;
    if (type == AxisType.dateTime) {
      final ticks = _dateTicks(range, step, length, config.localizations);
      if (ticks != null) return ticks;
    }
    return _evenTicks(
      range,
      step,
      length,
      type,
      style.usePiLabels,
      config.localizations,
    );
  }

  /// Visible world range of [axis].
  static ViewportRange visibleRange(PlotRenderContext ctx, PlotAxis axis) =>
      switch (axis) {
        PlotAxis.x => ctx.xRange,
        PlotAxis.left => ctx.yRange,
        PlotAxis.right => ctx.yRangeFor(YAxisSide.right),
      };

  /// Style of [axis], or `null` when the plot has no such axis.
  static AxisStyle? styleOf(PlotRenderContext ctx, PlotAxis axis) =>
      switch (axis) {
        PlotAxis.x => ctx.config.xAxis,
        PlotAxis.left => ctx.config.yAxis,
        PlotAxis.right => ctx.config.rightYAxis?.style,
      };

  /// Widens [spacing] by whole nice factors until two lines are at least
  /// [minGap] pixels apart.
  static double widen(
    double spacing,
    double range,
    double length, {
    double minGap = minMajorGap,
  }) => spacing * strideFor(length * spacing / range, minGap);

  /// Smallest of 1, 2, 5, 10, 20, 50, ... that spreads ticks [pitch] pixels
  /// apart to at least [needed] pixels.
  static int strideFor(double pitch, double needed) {
    if (!pitch.isFinite || pitch <= 0 || pitch >= needed) return 1;
    var base = 1;
    while (base < 1000000000) {
      for (final factor in const [1, 2, 5]) {
        if (factor * base * pitch >= needed) return factor * base;
      }
      base *= 10;
    }
    return base;
  }

  static AxisTicks _evenTicks(
    ViewportRange range,
    double step,
    double length,
    AxisType type,
    bool usePiLabels,
    PlotLocalizations words,
  ) {
    final spacing = widen(step, range.range, length);
    if (!isUsableSpacing(spacing)) return _none;
    // Half a pixel of slack keeps a tick that sits exactly on the edge.
    final slack = range.range / length / 2;
    final first = (range.min - slack) / spacing;
    final last = (range.max + slack) / spacing;
    if (!first.isFinite || !last.isFinite) return _none;
    // Past 2^53 steps from zero a double cannot tell two ticks apart.
    if (math.max(first.abs(), last.abs()) > 9007199254740992) return _none;
    // More ticks than the gap allows means that the range is beyond what a
    // step can divide, so there is nothing sensible to draw.
    if (last - first > 2 * length / minMajorGap + 2) return _none;
    final major = <double>[];
    final labels = <AxisTick>[];
    final largest = math.max(first.ceil().abs(), last.floor().abs()) * spacing;
    for (var i = first.ceil(); i <= last.floor(); i++) {
      final value = i * spacing;
      major.add(value);
      labels.add(
        AxisTick(
          value,
          formatTickValue(
            value,
            spacing,
            type,
            usePiLabels: usePiLabels,
            largest: largest,
            words: words,
          ),
          index: i,
        ),
      );
    }
    return AxisTicks._(major, labels, spacing);
  }

  static AxisTicks? _dateTicks(
    ViewportRange range,
    double step,
    double length,
    PlotLocalizations words,
  ) {
    final widened = widen(step, range.range, length);
    final calendar = DateTickStep.matching(widened);
    if (calendar == null) return null;
    final values = calendar.ticksIn(range.min, range.max);
    if (values.isEmpty) return null;
    return AxisTicks._(values, [
      for (final value in values)
        AxisTick(value, formatDateTick(value, calendar.unit, words)),
    ], null);
  }

  static AxisTicks _logTicks(
    PlotRenderContext ctx,
    ViewportRange range,
    double length,
  ) {
    if (range.min <= 0 || range.max <= 0) return _none;
    final words = ctx.config.localizations;
    final lo = math.log(range.min) / math.ln10;
    final hi = math.log(range.max) / math.ln10;
    final span = hi - lo;
    if (!span.isFinite || span <= 0) return _none;
    final slack = span / length / 2;
    final firstDecade = (lo - slack).ceil();
    final lastDecade = (hi + slack).floor();
    final stride = strideFor(length / span, minMajorGap);
    final decades = <double>[
      for (var d = firstDecade; d <= lastDecade; d++)
        if (d % stride == 0) math.pow(10.0, d).toDouble(),
    ];
    if (lastDecade - firstDecade >= 1) {
      return AxisTicks._(decades, [
        for (var d = firstDecade; d <= lastDecade; d++)
          if (d % stride == 0)
            AxisTick(
              math.pow(10.0, d).toDouble(),
              words.localizeNumber(PlotNumberFormatter.formatLogDecade(d)),
              index: d,
            ),
      ], null);
    }

    // At most one power of ten in view: label the 2, 3, ... 9 between them.
    final labels = <AxisTick>[];
    for (var d = (lo - slack).floor(); d <= (hi + slack).floor(); d++) {
      final decade = math.pow(10.0, d).toDouble();
      for (var m = 1; m <= 9; m++) {
        final value = m * decade;
        final position = d + math.log(m) / math.ln10;
        if (position < lo - slack || position > hi + slack) continue;
        labels.add(
          AxisTick(
            value,
            words.localizeNumber(
              PlotNumberFormatter.format(value, gridSpacing: decade),
            ),
          ),
        );
      }
    }
    if (labels.length >= 3) return AxisTicks._(decades, labels, null);

    // Zoomed far into one decade: the axis is close to linear there.
    final step = resolveAxisStep(
      ctx.config.chromeConfig,
      const AxisStyle(),
      AxisType.numerical,
      range.range,
      length,
      ctx.dataRect.shortestSide,
    );
    if (!isUsableSpacing(step)) return AxisTicks._(decades, labels, null);
    final even = _evenTicks(
      range,
      step,
      length,
      AxisType.numerical,
      false,
      words,
    );
    return AxisTicks._(even.major, [
      for (final tick in even.labels) AxisTick(tick.value, tick.label),
    ], null);
  }
}
