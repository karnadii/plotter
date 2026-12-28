import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// How well [color] can be told from [background], from 1 (not at all) to 21
/// (black on white), after the Web Content Accessibility Guidelines.
double contrastRatio(Color color, Color background) {
  final a = Color.alphaBlend(color, background).computeLuminance();
  final b = background.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}
