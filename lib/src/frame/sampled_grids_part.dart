part of 'plot_frame.dart';

/// Values at the points of a regular grid.
final class SampledGrid extends Equatable {
  /// Creates a grid of [columns] by [rows] values.
  const SampledGrid(
    this.values, {
    required this.columns,
    required this.rows,
    required this.x,
    required this.y,
  });

  /// The values, row by row from the lowest y; NaN where there is none.
  final List<double> values;

  /// The number of values in a row.
  final int columns;

  /// The number of rows.
  final int rows;

  /// The stretch of the x axis that the columns divide evenly.
  final AxisSpan x;

  /// The stretch of the y axis that the rows divide evenly.
  final AxisSpan y;

  @override
  List<Object?> get props => [values, columns, rows, x, y];
}

/// The colored cells of a [HeatmapSeries].
final class SampledHeatmapSeries extends SampledSeries {
  /// Wraps [source] with the value of every cell of [grid].
  const SampledHeatmapSeries(
    super.source,
    this.grid, {
    required this.minZ,
    required this.maxZ,
  });

  /// The value in the middle of every cell.
  final SampledGrid grid;

  /// Value that takes the first color: [HeatmapSeries.minZ], or else the
  /// lowest of the [grid].
  final double minZ;

  /// Value that takes the last color: [HeatmapSeries.maxZ], or else the
  /// highest of the [grid].
  final double maxZ;

  @override
  List<Object?> get props => [source, grid, minZ, maxZ];
}

/// The values from which the lines and bands of a [ContourSeries] are traced.
final class SampledContourSeries extends SampledSeries {
  /// Wraps [source] with the values of its expression and the [levels] to draw.
  const SampledContourSeries(super.source, this.grid, {required this.levels});

  /// The values of the expression.
  final SampledGrid grid;

  /// The values along which a line runs.
  final List<double> levels;

  @override
  List<Object?> get props => [source, grid, levels];
}

/// The values from which the curve or the region of an [ImplicitSeries] is
/// traced.
final class SampledImplicitSeries extends SampledSeries {
  /// Wraps [source] with the values of the left side minus the right side.
  const SampledImplicitSeries(
    super.source,
    this.grid, {
    required this.operator,
    required this.rewrittenExpression,
  });

  /// The left side minus the right side: zero on the curve.
  final SampledGrid grid;

  /// The sign between the two sides.
  final ImplicitOperator operator;

  /// The expression that [grid] has the values of.
  final String rewrittenExpression;

  @override
  List<Object?> get props => [source, grid, operator, rewrittenExpression];
}
