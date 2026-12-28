part of 'plot_series.dart';

/// One column of a [TableSeries].
///
/// Supply either [values] (literal numeric data) or [expression] (evaluated
/// by the parser once per row with `x` bound to the zero-based row index).
/// Exactly one of the two must be provided.
///
/// The optional [showPoints], [showLines] and [color] fields give a column its
/// own presentation without splitting the table into several series. A `null`
/// marker inherits the corresponding setting from the owning [TableSeries] or
/// its palette; only an explicit value overrides it.
final class TableColumn extends Equatable {
  /// Creates a literal column.
  const TableColumn.values(
    this.name,
    List<double> this.values, {
    this.showPoints,
    this.showLines,
    this.color,
    this.regressionModel,
    this.regressionDegree = 2,
    this.regressionShowResiduals = false,
    this.dragMode,
    this.xParam,
    this.yParam,
  }) : expression = null;

  /// Creates a computed column evaluated once per row.
  const TableColumn.expression(
    this.name,
    String this.expression, {
    this.showPoints,
    this.showLines,
    this.color,
    this.regressionModel,
    this.regressionDegree = 2,
    this.regressionShowResiduals = false,
    this.dragMode,
    this.xParam,
    this.yParam,
  }) : values = null;

  /// Column name. Rendering uses the series label in the legend; this
  /// name identifies the column for host-side serialization and tooltips.
  final String name;

  /// Literal values (one per row), or null for computed columns.
  final List<double>? values;

  /// Expression evaluated with `x` = row index, or null for literal columns.
  final String? expression;

  /// Per-column marker override; `null` inherits [TableSeries.showPoints].
  final bool? showPoints;

  /// Per-column line override; `null` inherits [TableSeries.showLines].
  final bool? showLines;

  /// Per-column color override; `null` uses the series palette / list colors.
  final Color? color;

  /// Optional regression model fitted to this column's resolved values.
  /// The sampler emits an extra [RegressionSeries] fit for the column.
  final RegressionModel? regressionModel;

  /// Polynomial degree used when [regressionModel] is `polynomial`.
  final int regressionDegree;

  /// Whether the emitted regression fit draws residual segments.
  final bool regressionShowResiduals;

  /// Optional drag constraint for a point bound to this column's parameters.
  final DragMode? dragMode;

  /// Parameter name bound to the dragged x coordinate. Required when
  /// [dragMode] is set; see [toDraggablePoint].
  final String? xParam;

  /// Parameter name bound to the dragged y coordinate. Required when
  /// [dragMode] is set; see [toDraggablePoint].
  final String? yParam;

  /// True when this column is computed.
  bool get isComputed => expression != null;

  /// Builds a regression series from this column's [values], where index `i`
  /// is the x (row) coordinate. Returns `null` unless a model was requested and
  /// at least two finite values are available.
  RegressionSeries? toRegressionSeries(List<double> values, {String? label}) {
    final model = regressionModel;
    if (model == null) return null;
    final data = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value.isFinite) data.add(Offset(i.toDouble(), value));
    }
    if (data.length < 2) return null;
    return RegressionSeries(
      data: data,
      model: model,
      degree: regressionDegree,
      showResiduals: regressionShowResiduals,
      label: label ?? '$name fit',
    );
  }

  /// Builds the interaction descriptor for this column, or `null` when the
  /// column is static. Hosts add the result to `Plot.draggablePoints` to opt
  /// a point bound to [xParam] / [yParam] into dragging.
  ///
  /// Throws [ArgumentError] if a drag mode is set without both parameter names.
  DraggablePoint? toDraggablePoint() {
    if (dragMode == null) return null;
    if (xParam == null || yParam == null) {
      throw ArgumentError(
        'TableColumn.toDraggablePoint requires xParam and yParam when dragMode is set',
      );
    }
    return DraggablePoint(
      xParam: xParam!,
      yParam: yParam!,
      dragMode: dragMode!,
      labelAnchor: LabelAnchor.above,
    );
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to clear a nullable override; the chosen source (values vs expression) is kept
  /// unless a replacement of the other form is supplied.
  TableColumn copyWith({
    String? name,
    List<double>? values,
    bool clearValues = false,
    String? expression,
    bool clearExpression = false,
    bool? showPoints,
    bool clearShowPoints = false,
    bool? showLines,
    bool clearShowLines = false,
    Color? color,
    bool clearColor = false,
    RegressionModel? regressionModel,
    bool clearRegressionModel = false,
    int? regressionDegree,
    bool? regressionShowResiduals,
    DragMode? dragMode,
    bool clearDragMode = false,
    String? xParam,
    bool clearXParam = false,
    String? yParam,
    bool clearYParam = false,
  }) {
    final nextName = name ?? this.name;
    final nextValues = clearValues ? null : (values ?? this.values);
    final nextExpression = clearExpression
        ? null
        : (expression ?? this.expression);
    final overrides = (
      showPoints: clearShowPoints ? null : (showPoints ?? this.showPoints),
      showLines: clearShowLines ? null : (showLines ?? this.showLines),
      color: clearColor ? null : (color ?? this.color),
      regressionModel: clearRegressionModel
          ? null
          : (regressionModel ?? this.regressionModel),
      dragMode: clearDragMode ? null : (dragMode ?? this.dragMode),
      xParam: clearXParam ? null : (xParam ?? this.xParam),
      yParam: clearYParam ? null : (yParam ?? this.yParam),
    );
    final common = (
      showPoints: overrides.showPoints,
      showLines: overrides.showLines,
      color: overrides.color,
      regressionModel: overrides.regressionModel,
      regressionDegree: regressionDegree ?? this.regressionDegree,
      regressionShowResiduals:
          regressionShowResiduals ?? this.regressionShowResiduals,
      dragMode: overrides.dragMode,
      xParam: overrides.xParam,
      yParam: overrides.yParam,
    );
    if (nextExpression != null) {
      return TableColumn.expression(
        nextName,
        nextExpression,
        showPoints: common.showPoints,
        showLines: common.showLines,
        color: common.color,
        regressionModel: common.regressionModel,
        regressionDegree: common.regressionDegree,
        regressionShowResiduals: common.regressionShowResiduals,
        dragMode: common.dragMode,
        xParam: common.xParam,
        yParam: common.yParam,
      );
    }
    if (nextValues != null) {
      return TableColumn.values(
        nextName,
        nextValues,
        showPoints: common.showPoints,
        showLines: common.showLines,
        color: common.color,
        regressionModel: common.regressionModel,
        regressionDegree: common.regressionDegree,
        regressionShowResiduals: common.regressionShowResiduals,
        dragMode: common.dragMode,
        xParam: common.xParam,
        yParam: common.yParam,
      );
    }
    throw ArgumentError.value(
      this,
      'column',
      'copyWith must leave at least one of values or expression non-null',
    );
  }

  @override
  List<Object?> get props => [
    name,
    values,
    expression,
    showPoints,
    showLines,
    color,
    regressionModel,
    regressionDegree,
    regressionShowResiduals,
    dragMode,
    xParam,
    yParam,
  ];
}

/// A table of named columns rendered as point/line series against the
/// zero-based row index. Computed columns are resolved through the
/// [ExpressionParser] at sampling time.
///
/// The row count is derived from the longest literal column. A table made
/// only of computed columns has no rows to iterate and therefore renders
/// nothing — include at least one literal column to drive row count.
final class TableSeries extends PlotSeries {
  /// The columns to render.
  final List<TableColumn> columns;

  /// Whether to draw a marker at each resolved value.
  final bool showPoints;

  /// Whether to connect consecutive values with a line.
  final bool showLines;

  /// Creates a table series.
  TableSeries({
    required this.columns,
    this.showPoints = true,
    this.showLines = false,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) {
    if (columns.isEmpty) {
      throw ArgumentError.value(columns, 'columns', 'must not be empty');
    }
    for (final column in columns) {
      if ((column.values == null) == (column.expression == null)) {
        throw ArgumentError.value(
          column,
          'column',
          'must supply exactly one of values or expression',
        );
      }
    }
  }

  /// Returns a copy with the given fields replaced.
  TableSeries copyWith({
    List<TableColumn>? columns,
    bool? showPoints,
    bool? showLines,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide? yAxis,
    bool? showInLegend,
    Object? id,
    bool clearId = false,
    bool? visible,
  }) => TableSeries(
    columns: columns ?? this.columns,
    showPoints: showPoints ?? this.showPoints,
    showLines: showLines ?? this.showLines,
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    lineWidth: lineWidth,
    dashPattern: dashPattern,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
    id: clearId ? null : (id ?? this.id),
    visible: visible ?? this.visible,
  );

  /// Equatable fields: table definition and render flags.
  @override
  List<Object?> get props => [columns, showPoints, showLines, ...baseProps];
}
