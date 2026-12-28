import 'package:flutter/services.dart' show MouseCursor;
import 'package:flutter/widgets.dart' show Offset;

import '../config/drag_mode.dart';
import '../series/snap_result.dart';

/// Where a tap or a drag on the canvas is, for a [PlotTool].
final class PlotPointer {
  /// Creates a pointer. The plot does this for you; make one yourself only to
  /// test a tool.
  const PlotPointer({
    required this.canvas,
    required this.world,
    required this.snapped,
    this.hit,
  });

  /// The position on the canvas, in logical pixels from its top left corner.
  final Offset canvas;

  /// The same position in data coordinates, on the left vertical axis.
  final Offset world;

  /// [world], or what is next to it according to [PlotTool.snapMode], such as a
  /// crossing of the grid.
  final Offset snapped;

  /// The series here: the one whose line is within 10 pixels, or else the
  /// topmost filled shape around this position.
  final SnapResult? hit;
}

/// What a tap and a drag on the canvas do in place of selecting a series and
/// moving the view.
///
/// Give one to `Plot.tool` while the user draws, moves or erases something:
///
/// ```dart
/// Offset? from, to;
///
/// final tool = PlotTool(
///   onDragStart: (pointer) {
///     from = pointer.snapped;
///     return true; // the drag draws, and the view stays
///   },
///   onDragUpdate: (pointer) => setState(() => to = pointer.snapped),
/// );
/// ```
///
/// A drag with two fingers still moves and zooms the view. The handles of
/// `Plot.draggablePoints` come before the tool.
final class PlotTool {
  /// Creates a tool; everything that is left out works as without one.
  const PlotTool({
    this.onTap,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.snapMode = DragSnapMode.snapToGrid,
    this.snapToMinorGrid = false,
    this.cursor,
  });

  /// Called on a tap. Return true to keep it from the plot, which otherwise
  /// selects what is there.
  final bool Function(PlotPointer pointer)? onTap;

  /// Called when a drag with one finger or the mouse begins, with the position
  /// where it was put down. Return true to take the drag; the plot moves the
  /// view otherwise, and doesn't call [onDragUpdate] and [onDragEnd].
  final bool Function(PlotPointer pointer)? onDragStart;

  /// Called for every move of a drag that the tool took.
  final void Function(PlotPointer pointer)? onDragUpdate;

  /// Called when a drag that the tool took ends, with its last position. A
  /// second finger ends it too.
  final void Function(PlotPointer pointer)? onDragEnd;

  /// What [PlotPointer.snapped] jumps to.
  ///
  /// [DragSnapMode.automatic] finds series too. While a series is being drawn or
  /// moved that is the series itself, which is always under the pointer.
  final DragSnapMode snapMode;

  /// Whether [PlotPointer.snapped] also stops at visible minor grid lines.
  final bool snapToMinorGrid;

  /// The mouse cursor over the canvas, or null for the one of the plot.
  final MouseCursor? cursor;
}
