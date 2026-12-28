import 'dart:ui';

/// Where [z] lies between [minZ] (0) and [maxZ] (1), with values outside the
/// range moved to its nearer end. In an empty range everything from [minZ] up
/// counts as 1.
double rampPosition(double z, double minZ, double maxZ) {
  final range = maxZ - minZ;
  if (!range.isFinite || range.abs() < 1e-12) return z >= minZ ? 1.0 : 0.0;
  return ((z - minZ) / range).clamp(0.0, 1.0).toDouble();
}

/// Color of the value [z] on a ramp that runs from the first of [colors] at
/// [minZ] to the last one at [maxZ].
///
/// A value that is no number is transparent.
Color colorOnRamp({
  required double z,
  required double minZ,
  required double maxZ,
  required List<Color> colors,
}) {
  const transparent = Color(0x00000000);
  if (!z.isFinite || colors.isEmpty) return transparent;
  if (colors.length == 1) return colors.first;
  final scaled = rampPosition(z, minZ, maxZ) * (colors.length - 1);
  final index = scaled.floor();
  if (index >= colors.length - 1) return colors.last;
  return Color.lerp(colors[index], colors[index + 1], scaled - index) ??
      transparent;
}
