/// The part of a frame one painter draws.
///
/// A heatmap or filled contours colour the whole plot area. They go between
/// the grid and the axes, so that the axes, their labels and the other series
/// stay readable, and a plot with one of them paints in this order: chrome
/// [ground], series [ground], chrome [front], series [front].
enum PaintPass {
  /// Everything at once, for a plot without such a series.
  all,

  /// Background and grid, or the series that colour the plot area.
  ground,

  /// Axes, labels and title, or all the other series.
  front,
}
