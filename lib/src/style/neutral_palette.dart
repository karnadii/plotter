import 'dart:ui' show Color;

/// Internal neutral greyscale palette shared by [PlotTheme.light],
/// [PlotTheme.dark], and adaptive chrome defaults.
abstract final class NeutralPalette {
  /// Lightest neutral shade (`#FAFAFA`).
  static const Color shade50 = Color(0xFFFAFAFA);

  /// Neutral shade 100 (`#F4F4F5`).
  static const Color shade100 = Color(0xFFF4F4F5);

  /// Neutral shade 200 (`#E4E4E7`).
  static const Color shade200 = Color(0xFFE4E4E7);

  /// Neutral shade 300 (`#D4D4D8`).
  static const Color shade300 = Color(0xFFD4D4D8);

  /// Neutral shade 400 (`#A1A1AA`).
  static const Color shade400 = Color(0xFFA1A1AA);

  /// Neutral shade 500 (`#71717A`).
  static const Color shade500 = Color(0xFF71717A);

  /// Neutral shade 600 (`#52525B`).
  static const Color shade600 = Color(0xFF52525B);

  /// Neutral shade 700 (`#3F3F46`).
  static const Color shade700 = Color(0xFF3F3F46);

  /// Neutral shade 800 (`#27272A`).
  static const Color shade800 = Color(0xFF27272A);

  /// Neutral shade 900 (`#18181B`).
  static const Color shade900 = Color(0xFF18181B);

  /// Darkest neutral shade (`#09090B`).
  static const Color shade950 = Color(0xFF09090B);
}
