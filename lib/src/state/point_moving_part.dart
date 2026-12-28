part of 'interaction_handler.dart';

/// Moving a [DraggablePoint], with a pointer or with the arrow keys.
extension PointMovingExt on InteractionHandler {
  /// Moves [point] as near to [cursor] as its settings allow.
  void _movePoint(
    DraggablePoint point,
    PlotRenderContext ctx, {
    required Offset cursor,
    required PlotParameters parameters,
    required PlotFrame? frame,
  }) => _putPoint(
    point,
    _placeFor(point, ctx, cursor: cursor, parameters: parameters, frame: frame),
    parameters,
  );

  void _putPoint(DraggablePoint point, Offset at, PlotParameters parameters) =>
      _parameters.value = parameters.withValues({
        point.xParam: at.dx,
        point.yParam: at.dy,
      });

  Offset _placeFor(
    DraggablePoint point,
    PlotRenderContext ctx, {
    required Offset cursor,
    required PlotParameters parameters,
    required PlotFrame? frame,
  }) {
    Offset? nearest(bool Function(PlotSeries series) where) {
      if (frame == null) return null;
      final snap = PlotPainterUtils.findSnapResult(
        cursor,
        ctx.size,
        frame,
        _config,
        ctx.panZoom,
        forceSnap: true,
        where: where,
      );
      return snap == null ? null : Offset(snap.x, snap.y);
    }

    final free = ctx.canvasToWorld(cursor);
    return resolveDrag(
      ctx,
      point,
      cursor: cursor,
      current: Offset(
        parameters.values[point.xParam] ?? free.dx,
        parameters.values[point.yParam] ?? free.dy,
      ),
      nearestOnSeries: () => point.seriesId == null
          ? null
          : nearest((series) => series.id == point.seriesId),
      // A shape that moves with the point is always under it, and would hold it
      // where it is.
      nearestObject: () => nearest(
        (series) =>
            series.yAxis == YAxisSide.left &&
            !usesAnyParameter(series, {point.xParam, point.yParam}),
      ),
    );
  }

  /// Moves [point] one step, [sideways] or [up] being -1 or 1, and returns where
  /// it is then. Returns null when it can't go there.
  ///
  /// A free point goes to the next round number. One that snaps or slides along
  /// a series goes to the next place that a pointer could drop it at.
  Offset? stepPoint(
    DraggablePoint point,
    Size size, {
    required int sideways,
    required int up,
    required bool isFine,
    required PlotParameters parameters,
    required PlotFrame? frame,
  }) {
    final x = parameters.values[point.xParam];
    final y = parameters.values[point.yParam];
    if (x == null || y == null) return null;
    final ctx = PlotRenderContext(_config, _viewportManager.panZoom, size);
    final current = Offset(x, y);
    final Offset? target;
    if (point.snapMode == DragSnapMode.off &&
        point.dragMode != DragMode.alongSeries) {
      target = stepFrom(
        ctx,
        current,
        sideways: sideways,
        up: up,
        isFine: isFine,
      );
    } else {
      target = _nextPlace(
        point,
        ctx,
        current: current,
        direction: Offset(sideways.toDouble(), -up.toDouble()),
        pixels: isFine ? 1 : 10,
        parameters: parameters,
        frame: frame,
      );
    }
    if (target != null) _putPoint(point, target, parameters);
    return target;
  }

  Offset? _nextPlace(
    DraggablePoint point,
    PlotRenderContext ctx, {
    required Offset current,
    required Offset direction,
    required double pixels,
    required PlotParameters parameters,
    required PlotFrame? frame,
  }) {
    final from = ctx.worldToCanvas(current);
    for (
      var cursor = from + direction * pixels;
      ctx.dataRect.inflate(1).contains(cursor);
      cursor += direction * pixels
    ) {
      final place = _placeFor(
        point,
        ctx,
        cursor: cursor,
        parameters: parameters,
        frame: frame,
      );
      final moved = ctx.worldToCanvas(place) - from;
      final ahead = moved.dx * direction.dx + moved.dy * direction.dy;
      if (ahead > 0.5) return place;
    }
    return null;
  }
}
