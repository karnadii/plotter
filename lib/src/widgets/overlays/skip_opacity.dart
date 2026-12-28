import 'package:material_ui/material_ui.dart';

/// Returns [child] unchanged when [opacity] is 1.0, otherwise wraps
/// it in an [Opacity] widget.
///
/// `Opacity` uses saveLayer under the hood, which is GPU-expensive
/// for tiny overlays. Skipping the widget in the common fully-opaque
/// case avoids the layer allocation with no visual change. Shared by
/// the legend, coordinate trace, and control dock (identical blocks).
Widget skipOpacityWhenOpaque({required double opacity, required Widget child}) {
  if (opacity >= 1.0) return child;
  return Opacity(opacity: opacity, child: child);
}
