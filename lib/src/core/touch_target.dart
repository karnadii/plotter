import 'package:flutter/foundation.dart';

/// How large something to press has to be for a finger on this platform, or 0
/// where a mouse is usual.
double get minTouchTarget => switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.fuchsia => 48,
  TargetPlatform.iOS => 44,
  _ => 0,
};
