import 'package:material_ui/material_ui.dart';

import '../core/date_ticks.dart';
import '../core/plot_number_formatter.dart';
import '../core/text_direction.dart';
import '../series/plot_point.dart';
import '../series/plot_series.dart';
import '../series/poi_kind.dart';

/// Every text that a plot shows or a screen reader says, in English.
///
/// For another language, extend this class, override the texts and hand them to
/// [PlotLocalizationsDelegate]:
///
/// ```dart
/// class IndonesianPlot extends PlotLocalizations {
///   const IndonesianPlot();
///
///   @override
///   String get decimalSeparator => ',';
///   @override
///   String get dockZoomIn => 'Perbesar';
///   // …
/// }
/// ```
///
/// A text that you leave out stays English, also one that a later version adds.
///
/// Some things are the same everywhere: the names of keys (`Ctrl`, `Shift`), the
/// letters `X` and `Y`, and the labels and formulas that you give the plot.
class PlotLocalizations {
  /// The English texts.
  const PlotLocalizations();

  /// The texts for the language of [context], or the English ones when the app
  /// has no [PlotLocalizationsDelegate] for it.
  static PlotLocalizations of(BuildContext context) =>
      Localizations.of<PlotLocalizations>(context, PlotLocalizations) ??
      const PlotLocalizations();

  // Numbers and dates.

  /// The mark between a whole number and its decimals.
  String get decimalSeparator => '.';

  /// [number] the way the language writes it. The plot has rounded it already
  /// and gives it in English notation, such as `-1.5`, `2.5×10⁶` or `45.5°`.
  ///
  /// The default puts in the [decimalSeparator]. Override it for other digits:
  ///
  /// ```dart sketch
  /// @override
  /// String localizeNumber(String number) => super
  ///     .localizeNumber(number)
  ///     .replaceAllMapped(RegExp('[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
  /// ```
  String localizeNumber(String number) => decimalSeparator == '.'
      ? number
      : number.replaceAll('.', decimalSeparator);

  /// A place in the plot, such as `(1.5, -2)`. [x] and [y] are numbers or dates
  /// in the notation of the language already.
  ///
  /// Where the [decimalSeparator] is a comma, a semicolon keeps them apart.
  String coordinates(String x, String y) =>
      decimalSeparator == ',' ? '($x; $y)' : '($x, $y)';

  /// The label of a tick on a date axis whose ticks are some [unit]s apart:
  /// `2026`, `2026-03`, `03-18`, `14:05` or `14:05:30`. A tick at midnight gets
  /// [DateTickUnit.day] on an axis of hours or minutes too.
  ///
  /// The package `intl` knows the names of the months:
  ///
  /// ```dart sketch
  /// @override
  /// String dateTick(DateTime date, DateTickUnit unit) => switch (unit) {
  ///   DateTickUnit.month => DateFormat.yMMM('id').format(date),
  ///   DateTickUnit.day => DateFormat.MMMd('id').format(date),
  ///   _ => super.dateTick(date, unit),
  /// };
  /// ```
  String dateTick(DateTime date, DateTickUnit unit) {
    final minutes = '${_two(date.hour)}:${_two(date.minute)}';
    final seconds = '$minutes:${_two(date.second)}';
    return switch (unit) {
      DateTickUnit.year => '${date.year}',
      DateTickUnit.month => '${date.year}-${_two(date.month)}',
      DateTickUnit.day => '${_two(date.month)}-${_two(date.day)}',
      DateTickUnit.hour || DateTickUnit.minute => minutes,
      DateTickUnit.second => seconds,
      DateTickUnit.millisecond =>
        '$seconds$decimalSeparator${'${date.millisecond}'.padLeft(3, '0')}',
    };
  }

  /// A whole date, as in a readout: `2026-03-18`, with the time after it when
  /// the plot shows a span so short that the [unit] is less than a day.
  String fullDate(DateTime date, DateTickUnit unit) {
    final day = '${date.year}-${_two(date.month)}-${_two(date.day)}';
    return unit.milliseconds < DateTickUnit.day.milliseconds
        ? '$day ${dateTick(date, unit)}'
        : day;
  }

  static String _two(int number) => '$number'.padLeft(2, '0');

  // Names of series.

  /// The name of [series], the one at [index] in the plot, in the legend and for
  /// a screen reader: its label, or its formula, or else [numberedSeries].
  String seriesName(PlotSeries series, int index) {
    final label = series.label;
    if (label != null) return label;
    return switch (series) {
      PointSeries(position: PlotPoint(literalOffset: final at?)) => coordinates(
        isolateNumber(localizeNumber(PlotNumberFormatter.format(at.dx))),
        isolateNumber(localizeNumber(PlotNumberFormatter.format(at.dy))),
      ),
      TextSeries() => series.resolvedText(localizeNumber: localizeNumber),
      _ =>
        series.defaultLabel(index) ??
            numberedSeries(seriesKindLabel(series), index + 1),
    };
  }

  /// The name of a series with neither a label nor a formula, from its
  /// [seriesKindLabel] and its [number] in the plot: `Circle 3`.
  String numberedSeries(String kind, int number) =>
      '$kind ${localizeNumber('$number')}';

  /// What kind of thing [series] is, such as `Circle`. A screen reader says it
  /// before the name.
  String seriesKindLabel(PlotSeries series) => switch (series) {
    FunctionSeries() => 'Function',
    ParametricSeries() => 'Parametric curve',
    PolarSeries() => 'Polar curve',
    ImplicitSeries() => 'Implicit relation',
    ContourSeries() => 'Contour lines',
    RegionBetweenSeries() => 'Region',
    SegmentSeries() => 'Segment',
    LineSeries() => 'Line',
    RaySeries() => 'Ray',
    CircleSeries() => 'Circle',
    EllipseSeries() => 'Ellipse',
    RectangleSeries() => 'Rectangle',
    ConicSeries() => 'Conic section',
    ArcSeries() => 'Arc',
    PolygonSeries() => 'Polygon',
    BezierSeries() => 'Bézier curve',
    AngleSeries() => 'Angle',
    PointSeries() => 'Point',
    DataSeries() => 'Data series',
    TableSeries() => 'Table',
    DotPlotSeries() => 'Dot plot',
    FrequencyPolygonSeries() => 'Frequency polygon',
    HistogramSeries() => 'Histogram',
    BoxPlotSeries() => 'Box plot',
    BarChartSeries() => 'Bar chart',
    RegressionSeries() => 'Regression',
    ComplexPointSeries() => 'Complex numbers',
    VectorSeries() => 'Vectors',
    VectorFieldSeries() => 'Vector field',
    SlopeFieldSeries() => 'Slope field',
    HeatmapSeries() => 'Heatmap',
    NumberLineSeries() => 'Number line',
    ImageSeries() => 'Image',
    TextSeries() => 'Text',
    PlotSeries() => 'Series',
  };

  // Dock tooltips.
  /// Tooltip for the zoom-in dock button.
  String get dockZoomIn => 'Zoom In';

  /// Tooltip for the zoom-out dock button.
  String get dockZoomOut => 'Zoom Out';

  /// Tooltip for the reset-view dock button.
  String get dockResetView => 'Reset View';

  /// Tooltip for the fit-to-data (Home) dock button.
  String get dockFitToData => 'Fit to Data';

  /// Tooltip for the enter-fullscreen dock button.
  String get dockFullscreen => 'Fullscreen';

  /// Tooltip for the exit-fullscreen dock button.
  String get dockExitFullscreen => 'Exit Fullscreen';

  /// Tooltip for the help dock button.
  String get dockHelp => 'Help';

  // Help dialog.
  /// Title of the help dialog.
  String get helpDialogTitle => 'Controls';

  /// Heading above what the keys do.
  String get helpKeyboardSectionTitle => 'Keyboard';

  /// Heading above what the mouse does.
  String get helpMouseSectionTitle => 'Mouse';

  /// Heading above what fingers do, on phones and tablets.
  String get helpTouchSectionTitle => 'Touch';

  /// Moving the view (drag, arrow keys).
  String get helpPanAction => 'Move the view';

  /// Zooming (scroll, pinch, `+` and `-`).
  String get helpZoomAction => 'Zoom in or out';

  /// Going back to the view the plot started with.
  String get helpResetAction => 'Reset the view';

  /// Undoing a change of the view.
  String get helpUndoAction => 'Undo';

  /// Redoing a change of the view.
  String get helpRedoAction => 'Redo';

  /// Zooming to a box drawn with the mouse.
  String get helpZoomToAreaAction => 'Zoom to an area';

  /// Stepping through the points of interest (`[` and `]`).
  String get helpPoiCycleAction => 'Next or previous key point';

  /// Selecting a curve or a point of interest.
  String get helpSelectAction => 'Select a curve or point';

  /// Help: a click with a key held down, when several can be selected.
  String get helpSelectMoreAction => 'Select more than one';

  /// Moving a draggable point.
  String get helpMovePointAction => 'Move a point';

  /// How: drag anywhere on the plot.
  String get helpDragHint => 'Drag';

  /// How: drag the point itself.
  String get helpDragPointHint => 'Drag the point';

  /// How: turn the scroll wheel.
  String get helpScrollHint => 'Scroll';

  /// How: pinch with two fingers.
  String get helpPinchHint => 'Pinch';

  /// How: click once with the mouse.
  String get helpClickHint => 'Click';

  /// How: click twice with the mouse.
  String get helpDoubleClickHint => 'Double-click';

  /// How: tap once with a finger.
  String get helpTapHint => 'Tap';

  /// How: tap twice with a finger.
  String get helpDoubleTapHint => 'Double-tap';

  // The card of a point of interest.

  /// What kind of point of interest it is.
  String poiKindLabel(PoiKind kind) => switch (kind) {
    PoiKind.root => 'Root',
    PoiKind.yIntercept => 'y-intercept',
    PoiKind.minimum => 'Minimum',
    PoiKind.maximum => 'Maximum',
    PoiKind.intersection => 'Intersection',
    PoiKind.inflection => 'Inflection',
    PoiKind.asymptote => 'Asymptote',
  };

  /// What the card is, for a screen reader.
  String get poiDetailTitle => 'Point of interest';

  /// How to close the card.
  String get poiDetailDismissHint => 'Tap blank space to close';

  /// The series that the point is on. [seriesLabel] is its label.
  String poiSeriesLine(String seriesLabel) => seriesLabel;

  // Shared by several overlays.

  /// The button that closes the help or a card.
  String get closeButton => 'Close';

  /// What stands before the zoom in the readout, as in `Z 1.5x`.
  String get zoomLabel => 'Z';

  // What a screen reader says about the plot.

  /// The name of the plot, with its [title] when it has one.
  String plotSemanticsLabel({String? title}) =>
      title == null || title.isEmpty ? 'Plot' : 'Plot: $title';

  /// What an axis shows. [axis] is its title, or `X` or `Y` without one.
  String plotSemanticsRange(String axis, String min, String max) =>
      '$axis from $min to $max';

  /// What the plot shows, after its name: the [view], which is made of
  /// [plotSemanticsRange] for both axes, and the names of its series.
  ///
  /// `"X from -10 to 10, Y from -10 to 10. Showing 2 series: sin(x), x^2."`
  String plotSemanticsValue({
    required String view,
    required List<String> seriesLabels,
  }) {
    if (seriesLabels.isEmpty) return '$view. No series.';
    final names = _firstOf(seriesLabels);
    return '$view. Showing ${seriesLabels.length} series: $names';
  }

  /// Said after [plotSemanticsValue] while series are selected.
  String plotSemanticsSelectedSeries(List<String> seriesLabels) =>
      seriesLabels.length == 1
      ? 'Selected: ${seriesLabels.single}.'
      : 'Selected ${seriesLabels.length} series: ${_firstOf(seriesLabels)}';

  // More names than these would take a minute to say. The count is exact.
  static String _firstOf(List<String> names) =>
      names.take(8).join(', ') + (names.length > 8 ? ', …' : '.');

  /// Said when a point of interest gets selected. [kindLabel] comes from
  /// [poiKindLabel] and [coordinates] from the method of that name.
  String plotSemanticsPoi(
    String kindLabel,
    String coordinates,
    String seriesLabel,
  ) => '$kindLabel at $coordinates, $seriesLabel';

  /// Said after [plotSemanticsValue] while the mouse is at a curve.
  String plotSemanticsSnap(String seriesLabel, String coordinates) =>
      'On $seriesLabel at $coordinates.';

  /// Moves the view, or a point, to the left. A screen reader offers this and
  /// the next ones as actions.
  String get moveLeftAction => 'Move left';

  /// Moves the view, or a point, to the right.
  String get moveRightAction => 'Move right';

  /// Moves the view, or a point, up.
  String get moveUpAction => 'Move up';

  /// Moves the view, or a point, down.
  String get moveDownAction => 'Move down';

  /// Selects the next point of interest.
  String get nextPoiAction => 'Next key point';

  /// Selects the point of interest before this one.
  String get previousPoiAction => 'Previous key point';

  /// Said while the first picture of the plot is being calculated.
  String get samplingIndicatorLabel => 'Sampling plot';
}
