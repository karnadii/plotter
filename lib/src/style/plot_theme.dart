import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'control_dock_style.dart';
import 'coordinate_readout_style.dart';
import 'crosshair_style.dart';
import 'help_overlay_style.dart';
import 'legend_style.dart';
import 'neutral_palette.dart';
import 'pinch_zoom_overlay_style.dart';
import 'selection_style.dart';

/// Immutable styling configuration for plot widget visual appearance.
///
/// All visual aspects of the plot — colors, line widths, font styles, padding,
/// and overlay sub-styles — are bundled here. Use [PlotTheme.light] or
/// [PlotTheme.dark] for the built-in neutral palette, [PlotTheme.print] for
/// paper, [PlotTheme.fromThemeData] to derive one from a Material [ThemeData], or
/// construct an instance directly for full control.
final class PlotTheme extends Equatable {
  /// The colors of the series, one after the other and then from the start
  /// again. Without any, the built-in ones are used.
  final List<Color>? seriesColors;

  /// Default stroke width for series lines, in logical pixels.
  final double lineWidth;

  /// Color of the axis lines and tick marks.
  final Color axisColor;

  /// The font of every text on the plot: tick labels, titles, the legend, the
  /// readout and the help. What it leaves out comes from the app's theme.
  ///
  /// The sizes and colors of the other styles win over it.
  final TextStyle? textStyle;

  /// Style for tick-mark numeric labels.
  final TextStyle? tickLabelStyle;

  /// Style for the plot title drawn above the data area.
  final TextStyle? titleStyle;

  /// Legend overlay configuration.
  final LegendStyle legend;

  /// Cursor-coordinate readout style (bottom-left by default).
  final CoordinateReadoutStyle coordinateReadout;

  /// Crosshair cursor visual style.
  final CrosshairStyle crosshair;

  /// Default color for annotation markers and labels.
  final Color annotationColor;

  /// Zoom-to-rect selection rectangle style.
  final PlotSelectionStyle selection;

  /// Floating control dock (zoom buttons, fullscreen, help) style.
  final ControlDockStyle controlDock;

  /// Keyboard-shortcut help overlay style.
  final HelpOverlayStyle helpOverlay;

  /// Pinch-zoom readout pill style.
  final PinchZoomOverlayStyle pinchZoomOverlay;

  /// Background color of the plot area.
  final Color backgroundColor;

  /// The ring around whatever the keyboard is on: the plot, one of its buttons,
  /// a row of the legend or a point to move.
  final Color focusColor;

  /// Padding (in logical pixels) between the widget edge and the data area.
  final EdgeInsets padding;

  /// Text color chosen for legibility on top of `legend.backgroundColor`.
  Color get legendTextColor => legend.backgroundColor.computeLuminance() > 0.5
      ? NeutralPalette.shade950
      : Colors.white;

  /// When `true` (default), annotation labels that would overlap a previously
  /// drawn label are skipped.
  final bool skipOverlappingAnnotationLabels;

  /// Builds a fully-customizable plot style with explicit values for every
  /// field. Prefer [PlotTheme.light], [PlotTheme.dark], or
  /// [PlotTheme.fromThemeData] for production use.
  const PlotTheme({
    this.seriesColors,
    this.lineWidth = 2.0,
    this.axisColor = NeutralPalette.shade800,
    this.textStyle,
    this.tickLabelStyle,
    this.titleStyle,
    this.legend = const LegendStyle(),
    this.coordinateReadout = const CoordinateReadoutStyle(),
    this.crosshair = const CrosshairStyle(),
    this.annotationColor = NeutralPalette.shade600,
    this.selection = const PlotSelectionStyle(),
    this.controlDock = const ControlDockStyle(),
    this.helpOverlay = const HelpOverlayStyle(),
    this.pinchZoomOverlay = const PinchZoomOverlayStyle(),
    this.backgroundColor = Colors.white,
    this.focusColor = NeutralPalette.shade900,
    this.padding = EdgeInsets.zero,
    this.skipOverlappingAnnotationLabels = true,
  });

  /// Neutral light theme (the package's default).
  factory PlotTheme.light() => PlotTheme._neutral(brightness: Brightness.light);

  /// Neutral dark theme.
  factory PlotTheme.dark() => PlotTheme._neutral(brightness: Brightness.dark);

  /// A theme for paper: black on white, with darker series that can still be
  /// told apart in gray and by most people who see fewer colors.
  ///
  /// Use it for a picture, as in `controller.toPng(theme: PlotTheme.print())`.
  /// A series with a color of its own keeps it.
  factory PlotTheme.print() {
    final light = PlotTheme.light();
    return light.copyWith(
      seriesColors: _printColors,
      axisColor: Colors.black,
      annotationColor: Colors.black,
      legend: light.legend.copyWith(
        opacity: 1,
        borderColor: NeutralPalette.shade400,
      ),
    );
  }

  // Next to each other they differ in brightness, and all of them stand out on
  // white by 3 to 1 at least.
  static const _printColors = [
    Color(0xFF1D3FB8), // blue
    Color(0xFFD9660A), // orange
    Color(0xFF57100F), // maroon
    Color(0xFF8E45AE), // purple
    Color(0xFF3F9B85), // green
    Color(0xFFAE1B08), // red
    Color(0xFF4C74F2), // light blue
    Color(0xFF003B36), // dark teal
    Color(0xFFDB1F52), // pink
    Color(0xFF2B657C), // slate
  ];

  /// Returns [light] when [brightness] is [Brightness.light], [dark]
  /// otherwise.
  factory PlotTheme.resolve({
    required PlotTheme light,
    required PlotTheme dark,
    required Brightness brightness,
  }) => brightness == Brightness.dark ? dark : light;

  factory PlotTheme._neutral({required Brightness brightness}) =>
      PlotTheme._fromRoles(_StyleRoles.neutral(brightness));

  /// Derives a plot style from the colors and the font of a Material
  /// [ThemeData].
  factory PlotTheme.fromThemeData(ThemeData theme) {
    return PlotTheme._fromRoles(_StyleRoles.fromScheme(theme.colorScheme))
        .withFontOf(theme);
  }

  /// This theme in the font of the app, unless [textStyle] names another.
  @internal
  PlotTheme withFontOf(ThemeData theme) {
    final font = theme.textTheme.bodyMedium;
    if (font == null) return this;
    return copyWith(
      textStyle: TextStyle(
        fontFamily: font.fontFamily,
        fontFamilyFallback: font.fontFamilyFallback,
      ).merge(textStyle),
    );
  }

  factory PlotTheme._fromRoles(_StyleRoles r) {
    return PlotTheme(
      axisColor: r.axis,
      annotationColor: r.annotation,
      legend: LegendStyle(
        backgroundColor: r.legendBg,
        borderColor: r.legendBorder,
      ),
      coordinateReadout: CoordinateReadoutStyle(
        backgroundColor: r.legendBg,
        borderColor: r.legendBorder,
        labelStyle: TextStyle(
          color: r.traceLabel,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
        valueStyle: TextStyle(
          color: r.traceValue,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      crosshair: CrosshairStyle(color: r.crosshair, snapStrokeColor: r.snap),
      selection: PlotSelectionStyle(
        fillColor: r.selectionFill,
        borderColor: r.selectionBorder,
      ),
      controlDock: ControlDockStyle(
        backgroundColor: r.dockBg,
        borderColor: r.dockBorder,
        iconColor: r.dockIcon,
        disabledIconColor: r.dockDisabled,
        hoverColor: r.dockHover,
      ),
      helpOverlay: HelpOverlayStyle(
        barrierColor: r.barrier,
        backgroundColor: r.helpBg,
        borderColor: r.helpBorder,
        headerIconColor: r.headerIcon,
        closeButtonColor: r.closeButton,
        keyCapBackgroundColor: r.keyCapBg,
        keyCapBorderColor: r.keyCapBorder,
        keyCapTextColor: r.keyCapText,
        textColor: r.helpText,
      ),
      pinchZoomOverlay: PinchZoomOverlayStyle(
        backgroundColor: r.pinchBg,
        textColor: r.pinchFg,
        textStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: r.pinchFg,
        ),
      ),
      backgroundColor: r.plotBg,
      focusColor: r.selectionBorder,
    );
  }

  /// Returns a copy with the given fields replaced.
  PlotTheme copyWith({
    List<Color>? seriesColors,
    bool clearSeriesColors = false,
    double? lineWidth,
    Color? axisColor,
    TextStyle? textStyle,
    bool clearTextStyle = false,
    TextStyle? tickLabelStyle,
    bool clearTickLabelStyle = false,
    TextStyle? titleStyle,
    bool clearTitleStyle = false,
    LegendStyle? legend,
    CoordinateReadoutStyle? coordinateReadout,
    CrosshairStyle? crosshair,
    Color? annotationColor,
    PlotSelectionStyle? selection,
    ControlDockStyle? controlDock,
    HelpOverlayStyle? helpOverlay,
    PinchZoomOverlayStyle? pinchZoomOverlay,
    Color? backgroundColor,
    Color? focusColor,
    EdgeInsets? padding,
    bool? skipOverlappingAnnotationLabels,
  }) => PlotTheme(
    seriesColors: clearSeriesColors
        ? null
        : (seriesColors ?? this.seriesColors),
    lineWidth: lineWidth ?? this.lineWidth,
    axisColor: axisColor ?? this.axisColor,
    textStyle: clearTextStyle ? null : (textStyle ?? this.textStyle),
    tickLabelStyle: clearTickLabelStyle
        ? null
        : (tickLabelStyle ?? this.tickLabelStyle),
    titleStyle: clearTitleStyle ? null : (titleStyle ?? this.titleStyle),
    legend: legend ?? this.legend,
    coordinateReadout: coordinateReadout ?? this.coordinateReadout,
    crosshair: crosshair ?? this.crosshair,
    annotationColor: annotationColor ?? this.annotationColor,
    selection: selection ?? this.selection,
    controlDock: controlDock ?? this.controlDock,
    helpOverlay: helpOverlay ?? this.helpOverlay,
    pinchZoomOverlay: pinchZoomOverlay ?? this.pinchZoomOverlay,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    focusColor: focusColor ?? this.focusColor,
    padding: padding ?? this.padding,
    skipOverlappingAnnotationLabels:
        skipOverlappingAnnotationLabels ?? this.skipOverlappingAnnotationLabels,
  );

  @override
  List<Object?> get props => [
    seriesColors,
    lineWidth,
    axisColor,
    textStyle,
    tickLabelStyle,
    titleStyle,
    legend,
    coordinateReadout,
    crosshair,
    annotationColor,
    selection,
    controlDock,
    helpOverlay,
    pinchZoomOverlay,
    backgroundColor,
    focusColor,
    padding,
    skipOverlappingAnnotationLabels,
  ];
}

class _StyleRoles {
  const _StyleRoles({
    required this.axis,
    required this.annotation,
    required this.legendBg,
    required this.legendBorder,
    required this.traceLabel,
    required this.traceValue,
    required this.crosshair,
    required this.snap,
    required this.selectionFill,
    required this.selectionBorder,
    required this.dockBg,
    required this.dockBorder,
    required this.dockIcon,
    required this.dockDisabled,
    required this.dockHover,
    required this.barrier,
    required this.helpBg,
    required this.helpBorder,
    required this.headerIcon,
    required this.closeButton,
    required this.keyCapBg,
    required this.keyCapBorder,
    required this.keyCapText,
    required this.helpText,
    required this.pinchBg,
    required this.pinchFg,
    required this.plotBg,
  });

  factory _StyleRoles.neutral(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final surface = isDark ? NeutralPalette.shade950 : Colors.white;
    final overlaySurface = isDark ? NeutralPalette.shade900 : Colors.white;
    final foreground = isDark
        ? NeutralPalette.shade50
        : NeutralPalette.shade950;
    final mutedFg = isDark ? NeutralPalette.shade400 : NeutralPalette.shade500;
    final border = isDark ? NeutralPalette.shade800 : NeutralPalette.shade200;
    final primary = isDark ? NeutralPalette.shade200 : NeutralPalette.shade900;
    return _StyleRoles(
      axis: isDark ? NeutralPalette.shade200 : NeutralPalette.shade800,
      annotation: isDark ? NeutralPalette.shade300 : NeutralPalette.shade600,
      legendBg: overlaySurface,
      legendBorder: border,
      traceLabel: mutedFg,
      traceValue: foreground,
      crosshair: isDark ? NeutralPalette.shade400 : NeutralPalette.shade500,
      snap: isDark ? NeutralPalette.shade950 : Colors.white,
      selectionFill: primary.withValues(alpha: 0.10),
      selectionBorder: primary,
      dockBg: overlaySurface,
      dockBorder: border,
      dockIcon: isDark ? NeutralPalette.shade50 : NeutralPalette.shade900,
      dockDisabled: isDark ? NeutralPalette.shade600 : NeutralPalette.shade400,
      dockHover: isDark ? NeutralPalette.shade800 : NeutralPalette.shade100,
      barrier: isDark ? const Color(0x80000000) : const Color(0x40000000),
      helpBg: overlaySurface,
      helpBorder: border,
      headerIcon: mutedFg,
      closeButton: mutedFg,
      keyCapBg: isDark ? NeutralPalette.shade800 : NeutralPalette.shade100,
      keyCapBorder: isDark ? NeutralPalette.shade700 : NeutralPalette.shade200,
      keyCapText: foreground,
      helpText: foreground,
      pinchBg: isDark ? NeutralPalette.shade50 : NeutralPalette.shade900,
      pinchFg: isDark ? NeutralPalette.shade950 : NeutralPalette.shade50,
      plotBg: surface,
    );
  }

  factory _StyleRoles.fromScheme(ColorScheme cs) {
    final isDark = cs.brightness == Brightness.dark;
    final overlaySurface = isDark ? cs.surfaceContainerLow : cs.surface;
    return _StyleRoles(
      axis: cs.onSurfaceVariant,
      annotation: cs.onSurfaceVariant,
      legendBg: overlaySurface,
      legendBorder: cs.outlineVariant,
      traceLabel: cs.onSurfaceVariant,
      traceValue: cs.onSurface,
      crosshair: cs.outline,
      snap: isDark ? Colors.black : Colors.white,
      selectionFill: cs.primary.withValues(alpha: 0.1),
      selectionBorder: cs.primary,
      dockBg: overlaySurface,
      dockBorder: cs.outlineVariant,
      dockIcon: cs.onSurface,
      dockDisabled: cs.outlineVariant,
      dockHover: isDark ? cs.surfaceContainerHighest : cs.surfaceContainerHigh,
      barrier: isDark ? const Color(0x80000000) : const Color(0x40000000),
      helpBg: overlaySurface,
      helpBorder: cs.outlineVariant,
      headerIcon: cs.onSurfaceVariant,
      closeButton: cs.onSurfaceVariant,
      keyCapBg: isDark ? cs.surfaceContainerHigh : cs.surfaceContainer,
      keyCapBorder: cs.outlineVariant,
      keyCapText: cs.onSurface,
      helpText: cs.onSurface,
      pinchBg: isDark ? Colors.white : Colors.black,
      pinchFg: isDark ? Colors.black : Colors.white,
      plotBg: cs.surface,
    );
  }

  final Color axis;
  final Color annotation;
  final Color legendBg;
  final Color legendBorder;
  final Color traceLabel;
  final Color traceValue;
  final Color crosshair;
  final Color snap;
  final Color selectionFill;
  final Color selectionBorder;
  final Color dockBg;
  final Color dockBorder;
  final Color dockIcon;
  final Color dockDisabled;
  final Color dockHover;
  final Color barrier;
  final Color helpBg;
  final Color helpBorder;
  final Color headerIcon;
  final Color closeButton;
  final Color keyCapBg;
  final Color keyCapBorder;
  final Color keyCapText;
  final Color helpText;
  final Color pinchBg;
  final Color pinchFg;
  final Color plotBg;
}
