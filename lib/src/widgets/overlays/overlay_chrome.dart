import 'package:material_ui/material_ui.dart';

import '../../style/neutral_palette.dart';

/// Returns Tailwind/shadcn-style subtle shadow layers tuned for [surface]
/// brightness.
List<BoxShadow> shadcnOverlayShadows(Color surface, {bool elevated = false}) {
  final isDark = surface.computeLuminance() < 0.5;
  if (elevated) {
    return isDark
        ? const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ];
  }
  return isDark
      ? const [
          BoxShadow(
            color: Color(0x4D000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ];
}

/// Muted hover/active surface tint matching shadcn/ui Zinc tokens.
Color shadcnMutedSurface(Color surface) => surface.computeLuminance() < 0.5
    ? NeutralPalette.shade800
    : NeutralPalette.shade100;

/// Pressed surface tint matching shadcn/ui Zinc tokens.
Color shadcnPressedSurface(Color surface) => surface.computeLuminance() < 0.5
    ? NeutralPalette.shade700
    : NeutralPalette.shade200;

/// Inverted popover decoration for shadcn-style tooltips.
BoxDecoration shadcnTooltipDecoration(Color surface) {
  final isDark = surface.computeLuminance() < 0.5;
  return BoxDecoration(
    color: isDark ? NeutralPalette.shade50 : NeutralPalette.shade900,
    borderRadius: BorderRadius.circular(6),
    boxShadow: shadcnOverlayShadows(surface),
  );
}

/// Text style matching [shadcnTooltipDecoration].
TextStyle shadcnTooltipTextStyle(Color surface) {
  final isDark = surface.computeLuminance() < 0.5;
  return TextStyle(
    color: isDark ? NeutralPalette.shade950 : NeutralPalette.shade50,
    fontSize: 11,
    fontWeight: FontWeight.w500,
  );
}
