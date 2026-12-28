import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:material_ui/material_ui.dart';

import '../annotation/plot_annotation.dart';
import '../config/axis_style.dart';
import '../config/plot_grid.dart';
import '../config/plot_interaction.dart';
import '../config/scale_spec.dart';
import '../config/secondary_axis_spec.dart';
import '../config/viewport_spec.dart';
import '../core/constants.dart';
import '../core/label_layout_cache.dart';
import '../config/plot_chrome_config.dart';
import '../l10n/plot_localizations.dart';
import 'interfaces/plot_renderers.dart';
import '../series/plot_series.dart';
import '../style/neutral_palette.dart';
import '../style/plot_theme.dart';

class _SeriesColorCache {
  PlotTheme? _style;
  List<Color>? _paletteSnapshot;
  final Map<int, List<Color>> _byCount = {};

  List<Color> resolve(
    PlotTheme style,
    int count,
    List<Color> Function() compute,
  ) {
    if (!identical(_style, style) ||
        _style != style ||
        !_samePalette(_paletteSnapshot, style.seriesColors)) {
      _byCount.clear();
      _style = style;
      final seriesColors = style.seriesColors;
      _paletteSnapshot = seriesColors == null ? null : List.of(seriesColors);
    }
    return _byCount.putIfAbsent(count, compute);
  }

  static bool _samePalette(List<Color>? a, List<Color>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Fully-applied plot configuration consumed by renderers and samplers.
final class ResolvedConfig extends Equatable {
  /// Base world-coordinate bounds (before pan/zoom).
  final ViewportSpec viewport;

  /// Interaction behavior flags.
  final PlotInteraction interaction;

  /// Grid configuration.
  final PlotGrid grid;

  /// X-axis display configuration.
  final AxisStyle xAxis;

  /// Left Y-axis display configuration.
  final AxisStyle yAxis;

  /// Optional right Y-axis bounds and styling.
  final SecondaryAxisSpec? rightYAxis;

  /// Static annotations drawn over the data.
  final List<PlotAnnotation> annotations;

  /// Axis scale type (linear/log) and data type.
  final ScaleSpec scale;

  /// Visual style (colors, fonts, padding).
  final PlotTheme theme;

  /// The selected series; empty when none is.
  final List<PlotSeries> selectedSeries;

  /// Whether a grid with `color == null` adapts to the active background color.
  final bool adaptGridToBackground;

  /// Chrome strategy configuration (spacing ladder, opacity layers, polar
  /// label density).
  final PlotChromeConfig chromeConfig;

  /// Per-plot renderer overrides.
  final PlotRenderers renderers;

  /// Optional plot title rendered above the chart area.
  final String? title;

  /// The text size that the reader chose on their device.
  final TextScaler textScaler;

  /// Whether the reader asked their device for bold text.
  final bool boldText;

  /// The texts, and how to write numbers and dates, in the reader's language.
  final PlotLocalizations localizations;

  /// Room between the edge of the widget and the data: the padding of the
  /// theme, and at the top at least enough for the [title].
  late final EdgeInsets padding = _paddingWithTitle();

  final _SeriesColorCache _colorCache = _SeriesColorCache();

  /// Resolves the user-facing optionals into a single configuration object.
  ResolvedConfig({
    ViewportSpec? viewport,
    PlotInteraction? interaction,
    PlotGrid? grid,
    this.xAxis = const AxisStyle(),
    this.yAxis = const AxisStyle(),
    this.rightYAxis,
    this.annotations = const <PlotAnnotation>[],
    ScaleSpec? scale,
    PlotTheme? theme,
    this.selectedSeries = const [],
    this.adaptGridToBackground = true,
    this.chromeConfig = PlotChromeConfig.standard,
    this.renderers = const PlotRenderers.empty(),
    this.title,
    this.textScaler = TextScaler.noScaling,
    this.boldText = false,
    this.localizations = const PlotLocalizations(),
  }) : viewport = viewport ?? const ViewportSpec(),
       interaction = interaction ?? const PlotInteraction(),
       grid = _resolveGrid(
         grid,
         theme ?? PlotTheme.light(),
         adapt: adaptGridToBackground,
       ),
       scale = scale ?? const ScaleSpec(),
       theme = theme ?? PlotTheme.light() {
    _validateViewport(this.viewport);
  }

  static final Map<_GridAdaptKey, PlotGrid> _gridAdaptCache = {};

  static PlotGrid _resolveGrid(
    PlotGrid? grid,
    PlotTheme style, {
    required bool adapt,
  }) {
    final gridConfig = grid ?? const CartesianGrid();
    final Color? rawColor = switch (gridConfig) {
      NoGrid() => null,
      CartesianGrid(:final color) => color,
      PolarGrid(:final color) => color,
      DotGrid(:final color) => color,
      IsometricGrid(:final color) => color,
    };
    if (!adapt || gridConfig is NoGrid || rawColor != null) {
      return gridConfig;
    }

    final background = style.backgroundColor;
    final key = _GridAdaptKey(gridConfig, background);
    final cached = _gridAdaptCache[key];
    if (cached != null) return cached;

    final isDark = background.computeLuminance() < 0.5;
    final major = NeutralPalette.shade500;
    final minor = isDark ? NeutralPalette.shade600 : NeutralPalette.shade400;
    final subMinor = isDark ? NeutralPalette.shade700 : NeutralPalette.shade300;

    final PlotGrid adapted = switch (gridConfig) {
      NoGrid() => gridConfig,
      CartesianGrid() => gridConfig.copyWith(
        color: major,
        minorColor: gridConfig.minorColor ?? minor,
        subMinorColor: gridConfig.subMinorColor ?? subMinor,
      ),
      PolarGrid() => gridConfig.copyWith(
        color: major,
        minorColor: gridConfig.minorColor ?? minor,
        subMinorColor: gridConfig.subMinorColor ?? subMinor,
      ),
      DotGrid() => gridConfig.copyWith(color: major),
      IsometricGrid() => gridConfig.copyWith(
        color: major,
        minorColor: gridConfig.minorColor ?? minor,
      ),
    };
    if (_gridAdaptCache.length >= 32) _gridAdaptCache.clear();
    _gridAdaptCache[key] = adapted;
    return adapted;
  }

  static void _validateViewport(ViewportSpec vp) {
    final bounds = [vp.xMin, vp.xMax, vp.yMin, vp.yMax];
    for (final v in bounds) {
      if (v.isNaN || v.isInfinite) {
        throw ArgumentError.value(
          vp,
          'viewport',
          'ViewportSpec bounds must be finite; got $vp',
        );
      }
    }
    if (vp.xMin >= vp.xMax) {
      throw ArgumentError.value(
        vp,
        'viewport',
        'ViewportSpec.xMin (${vp.xMin}) must be less than xMax (${vp.xMax})',
      );
    }
    if (vp.yMin >= vp.yMax) {
      throw ArgumentError.value(
        vp,
        'viewport',
        'ViewportSpec.yMin (${vp.yMin}) must be less than yMax (${vp.yMax})',
      );
    }
  }

  /// Whether zoom controls are visible (respects both config and interaction).
  @internal
  bool get effectiveShowZoomControls =>
      interaction.enableZoom && interaction.showZoomControls;

  /// Whether the fullscreen button is visible.
  @internal
  bool get effectiveShowFullscreenButton =>
      (interaction.enablePan || interaction.enableZoom) &&
      interaction.showFullscreenButton;

  /// Whether the help button is visible.
  @internal
  bool get effectiveShowHelpButton =>
      interaction.enableKeyboard && interaction.showHelpButton;

  /// Whether the fit-to-data (Home) button is visible.
  @internal
  bool get effectiveShowFitButton =>
      interaction.showZoomControls && interaction.showFitButton;

  /// Returns a cached unmodifiable palette of [count] colors for series.
  List<Color> resolveSeriesColors(int count) {
    return _colorCache.resolve(theme, count, () => _resolvePalette(count));
  }

  List<Color> _resolvePalette(int count) {
    final custom = theme.seriesColors;
    final palette = custom == null || custom.isEmpty
        ? PlotConstants.defaultColorPalette
        : custom;
    return List.unmodifiable([
      for (var i = 0; i < count; i++) palette[i % palette.length],
    ]);
  }

  /// Returns a copy with the given fields replaced.
  ResolvedConfig copyWith({
    ViewportSpec? viewport,
    PlotInteraction? interaction,
    PlotGrid? grid,
    AxisStyle? xAxis,
    AxisStyle? yAxis,
    SecondaryAxisSpec? rightYAxis,
    bool clearRightYAxis = false,
    List<PlotAnnotation>? annotations,
    bool clearAnnotations = false,
    ScaleSpec? scale,
    PlotTheme? theme,
    List<PlotSeries>? selectedSeries,
    bool? adaptGridToBackground,
    PlotChromeConfig? chromeConfig,
    PlotRenderers? renderers,
    String? title,
    bool clearTitle = false,
    TextScaler? textScaler,
    bool? boldText,
    PlotLocalizations? localizations,
  }) {
    final newStyle = theme ?? this.theme;
    final newAdapt = adaptGridToBackground ?? this.adaptGridToBackground;
    final resolvedGrid = grid == null
        ? this.grid
        : _resolveGrid(grid, newStyle, adapt: newAdapt);
    return ResolvedConfig(
      viewport: viewport ?? this.viewport,
      interaction: interaction ?? this.interaction,
      grid: resolvedGrid,
      xAxis: xAxis ?? this.xAxis,
      yAxis: yAxis ?? this.yAxis,
      rightYAxis: clearRightYAxis ? null : (rightYAxis ?? this.rightYAxis),
      annotations: clearAnnotations
          ? const <PlotAnnotation>[]
          : (annotations ?? this.annotations),
      scale: scale ?? this.scale,
      theme: newStyle,
      selectedSeries: selectedSeries ?? this.selectedSeries,
      adaptGridToBackground: newAdapt,
      chromeConfig: chromeConfig ?? this.chromeConfig,
      renderers: renderers ?? this.renderers,
      title: clearTitle ? null : (title ?? this.title),
      textScaler: textScaler ?? this.textScaler,
      boldText: boldText ?? this.boldText,
      localizations: localizations ?? this.localizations,
    );
  }

  /// The style of a text on the canvas: [style] over the font of the theme, in
  /// the text size that the reader chose on their device, and bold where they
  /// asked for that.
  ///
  /// [color], [fontSize] and [fontWeight] hold where [style] says nothing. Use
  /// it in a renderer of your own, so that its labels match the others.
  TextStyle textStyle({
    TextStyle? style,
    Color? color,
    double fontSize = PlotConstants.labelFontSize,
    FontWeight? fontWeight,
  }) {
    final merged = (theme.textStyle ?? const TextStyle())
        .merge(
          TextStyle(
            color: color ?? theme.axisColor,
            fontSize: fontSize,
            fontWeight: fontWeight,
          ),
        )
        .merge(style)
        .merge(boldText ? const TextStyle(fontWeight: FontWeight.bold) : null);
    if (textScaler == TextScaler.noScaling) return merged;
    return merged.copyWith(
      fontSize: textScaler.scale(merged.fontSize ?? fontSize),
    );
  }

  /// The style of the [title].
  TextStyle get titleTextStyle => textStyle(
    style: theme.titleStyle,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  EdgeInsets _paddingWithTitle() {
    final padding = theme.padding;
    final title = this.title;
    if (title == null || title.isEmpty) return padding;
    final height = LabelLayoutCache.instance
        .acquire(title, titleTextStyle)
        .height;
    return padding.copyWith(top: math.max(padding.top, height + 12));
  }

  @override
  List<Object?> get props => [
    viewport,
    interaction,
    grid,
    xAxis,
    yAxis,
    rightYAxis,
    annotations,
    scale,
    theme,
    selectedSeries,
    adaptGridToBackground,
    chromeConfig,
    renderers,
    title,
    textScaler,
    boldText,
    localizations,
  ];
}

class _GridAdaptKey extends Equatable {
  const _GridAdaptKey(this.grid, this.backgroundColor);

  final PlotGrid grid;
  final Color backgroundColor;

  @override
  List<Object?> get props => [grid, backgroundColor];
}
