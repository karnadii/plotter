import '../config/viewport_spec.dart';
import '../rendering/pan_zoom.dart';

/// Everything that decides which part of the plane a plot shows.
///
/// The bounds count too, because Home fits them to the data. A pan and a zoom
/// alone would show another place with other bounds.
typedef ViewPosition = ({ViewportSpec bounds, PanZoom panZoom});
