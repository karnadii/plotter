part of 'viewport_manager.dart';

/// A stretch of an axis in canvas distances, which are decades on a log axis.
typedef _Stretch = ({double center, double range});

/// What a canvas shows, and the part of it that the zoom takes away.
typedef _Window = ({_Stretch x, _Stretch y});

_Window _windowOf(ResolvedConfig config, PanZoom panZoom, Size canvas) {
  final ctx = PlotRenderContext(config, panZoom, canvas);
  return (
    x: (center: ctx.worldCenterX + panZoom.panX, range: ctx.worldRangeX),
    y: (center: ctx.worldCenterY + panZoom.panY, range: ctx.worldRangeY),
  );
}

/// The stretch at [t] on the way between two others.
///
/// It grows or shrinks by the same share in every moment, and the place that
/// both ends show at the same spot stays there. A straight line between the
/// two would first fly past the place that a deep zoom goes to.
_Stretch _between(_Stretch from, _Stretch to, double t) {
  final ratio = to.range / from.range;
  final grown = pow(ratio, t).toDouble();
  final share = (ratio - 1).abs() < 1e-6 ? t : (grown - 1) / (ratio - 1);
  return (
    center: from.center + (to.center - from.center) * share,
    range: from.range * grown,
  );
}

/// One animated move of the view.
class _Move {
  _Move({required this.from, required this.to, required this.isReplay});

  final ViewPosition from;
  final ViewPosition to;

  /// Whether this is an undo or a redo, which is not recorded again.
  final bool isReplay;

  /// What the canvas shows at both ends, when the bounds change on the way.
  ({_Window from, _Window to})? windows;

  /// This move with its pan and zoom only, inside other [bounds].
  _Move within(ViewportSpec bounds) => _Move(
    from: (bounds: bounds, panZoom: from.panZoom),
    to: (bounds: bounds, panZoom: to.panZoom),
    isReplay: isReplay,
  );

  /// The view at [t], from 0 to 1.
  ViewPosition at(double t, ScaleSpec scale) {
    if (t >= 1) return to;
    final (a, b) = (from.panZoom, to.panZoom);
    final (rangeA, rangeB) = (1 / a.zoom, 1 / b.zoom);
    final windows = this.windows;
    if (windows == null) {
      final x = _between(
        (center: a.panX, range: rangeA),
        (center: b.panX, range: rangeB),
        t,
      );
      final y = _between(
        (center: a.panY, range: rangeA),
        (center: b.panY, range: rangeB),
        t,
      );
      return (
        bounds: to.bounds,
        panZoom: PanZoom(zoom: 1 / x.range, panX: x.center, panY: y.center),
      );
    }
    // The canvas goes evenly from one window to the other. The zoom does so on
    // its own, for the plots that are linked to this one, and the bounds are
    // what is left.
    final zoom = a.zoom * pow(b.zoom / a.zoom, t).toDouble();
    final x = _split(windows.from.x, windows.to.x, a, b, a.panX, b.panX, t);
    final y = _split(windows.from.y, windows.to.y, a, b, a.panY, b.panY, t);
    final (xMin, xMax) = _ends(x.bounds, scale.xScale);
    final (yMin, yMax) = _ends(y.bounds, scale.yScale);
    return (
      bounds: to.bounds.copyWith(
        xMin: xMin,
        xMax: xMax,
        yMin: yMin,
        yMax: yMax,
      ),
      panZoom: PanZoom(zoom: zoom, panX: x.pan, panY: y.pan),
    );
  }

  /// The bounds and the pan of one axis that together show the window at [t].
  ///
  /// The pan is a share of the bounds here, since that is what limits it.
  static ({_Stretch bounds, double pan}) _split(
    _Stretch from,
    _Stretch to,
    PanZoom a,
    PanZoom b,
    double panA,
    double panB,
    double t,
  ) {
    final window = _between(from, to, t);
    final range = window.range * a.zoom * pow(b.zoom / a.zoom, t);
    final shareA = panA / (from.range * a.zoom);
    final shareB = panB / (to.range * b.zoom);
    final pan = (shareA + (shareB - shareA) * t) * range;
    return (bounds: (center: window.center - pan, range: range), pan: pan);
  }

  static (double, double) _ends(_Stretch stretch, ScaleType scale) {
    final low = stretch.center - stretch.range / 2;
    final high = stretch.center + stretch.range / 2;
    return scale == ScaleType.logarithmic
        ? (pow(10, low).toDouble(), pow(10, high).toDouble())
        : (low, high);
  }
}
