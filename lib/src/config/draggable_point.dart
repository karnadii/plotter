import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import 'drag_mode.dart';

/// A user-draggable point bound to function parameters `xParam` and `yParam`.
final class DraggablePoint extends Equatable {
  /// Name of the parameter driving the point's x coordinate.
  final String xParam;

  /// Name of the parameter driving the point's y coordinate.
  final String yParam;

  /// Fill color of the point; `null` falls back to the theme's accent color.
  final Color? color;

  /// Visual radius of the point in logical pixels.
  final double radius;

  /// Motion constraint applied while dragging (default [DragMode.free]).
  final DragMode dragMode;

  /// Grid snapping policy applied while dragging (default [DragSnapMode.off]).
  final DragSnapMode snapMode;

  /// Whether the point also snaps to the minor grid lines that are visible, and
  /// not only to the major ones.
  final bool snapToMinorGrid;

  /// ID ([PlotSeries.id]) of the series an [DragMode.alongSeries] point slides
  /// along. Unused by other modes.
  final Object? seriesId;

  /// Where the point's label sits relative to the marker.
  final LabelAnchor labelAnchor;

  /// Optional display label drawn beside the handle.
  ///
  /// When `null` (default), falls back to [xParam]. Pass `''` to hide the
  /// label.
  final String? label;

  /// Creates a draggable point bound to the named parameters.
  const DraggablePoint({
    required this.xParam,
    required this.yParam,
    this.color,
    this.radius = 10.0,
    this.dragMode = DragMode.free,
    this.snapMode = DragSnapMode.off,
    this.snapToMinorGrid = false,
    this.seriesId,
    this.labelAnchor = LabelAnchor.above,
    this.label,
  }) : assert(radius > 0, 'DraggablePoint: `radius` must be > 0.');

  /// Returns a copy with selected fields replaced.
  DraggablePoint copyWith({
    String? xParam,
    String? yParam,
    Color? color,
    bool clearColor = false,
    double? radius,
    DragMode? dragMode,
    DragSnapMode? snapMode,
    bool? snapToMinorGrid,
    Object? seriesId,
    bool clearSeriesId = false,
    LabelAnchor? labelAnchor,
    String? label,
    bool clearLabel = false,
  }) => DraggablePoint(
    xParam: xParam ?? this.xParam,
    yParam: yParam ?? this.yParam,
    color: clearColor ? null : (color ?? this.color),
    radius: radius ?? this.radius,
    dragMode: dragMode ?? this.dragMode,
    snapMode: snapMode ?? this.snapMode,
    snapToMinorGrid: snapToMinorGrid ?? this.snapToMinorGrid,
    seriesId: clearSeriesId ? null : (seriesId ?? this.seriesId),
    labelAnchor: labelAnchor ?? this.labelAnchor,
    label: clearLabel ? null : (label ?? this.label),
  );

  @override
  List<Object?> get props => [
    xParam,
    yParam,
    color,
    radius,
    dragMode,
    snapMode,
    snapToMinorGrid,
    seriesId,
    labelAnchor,
    label,
  ];
}
