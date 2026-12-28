import 'package:flutter/widgets.dart';

/// Whether the person asked their device for less motion.
///
/// Android and the browser say so with [MediaQueryData.disableAnimations],
/// which an app can set as well. iOS and macOS have a flag of their own.
bool prefersReducedMotion(BuildContext context) {
  // Read without a dependency, as this is asked when something starts to move.
  final media = context.getInheritedWidgetOfExactType<MediaQuery>();
  return (media?.data.disableAnimations ?? false) ||
      View.of(context).platformDispatcher.accessibilityFeatures.reduceMotion;
}
