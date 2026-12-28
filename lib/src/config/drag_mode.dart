/// Constraint applied while dragging a [DraggablePoint].
///
/// `free` (default) moves both coordinates with the cursor. [horizontal] and
/// [vertical] lock one coordinate, and [alongSeries] projects the cursor onto
/// the nearest point of the series whose [PlotSeries.id] matches `seriesId`.
enum DragMode {
  /// Both x and y follow the cursor.
  free,

  /// Horizontal motion only: x follows the cursor, y is pinned.
  horizontal,

  /// Vertical motion only: y follows the cursor, x is pinned.
  vertical,

  /// The point slides along the curve identified by `seriesId`.
  alongSeries,
}

/// Grid snapping policy applied while dragging a [DraggablePoint].
///
/// Applied after [DragMode] constraints (except for [DragMode.alongSeries],
/// whose point belongs to its curve).
enum DragSnapMode {
  /// No snapping — the point follows the cursor freely (default).
  off,

  /// Snap to a crossing of the visible grid when it is within 10 pixels.
  snapToGrid,

  /// Always go from one crossing of the visible grid to the next.
  lockToGrid,

  /// Snap to whatever is within 10 pixels: a series, or else a crossing of the
  /// grid. Series whose formulas use the point itself don't count.
  automatic,
}

/// Where a draggable point's label sits relative to the marker.
enum LabelAnchor {
  /// Above the marker.
  above,

  /// Below the marker.
  below,

  /// To the left of the marker.
  left,

  /// To the right of the marker.
  right,
}
