import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/touch_target.dart';
import '../../l10n/plot_localizations.dart';
import '../../rendering/pan_zoom.dart';
import '../../rendering/resolved_config.dart';
import '../../style/control_dock_style.dart';
import '../covered_areas.dart';
import 'dock_item.dart';
import 'overlay_button.dart';
import 'overlay_chrome.dart';
import 'skip_opacity.dart';

/// Floating toolbar with zoom-in, zoom-out, reset-zoom, fullscreen,
/// and help buttons.
///
/// Visibility of each default button is gated by
/// [ResolvedConfig.effectiveShowZoomControls],
/// `effectiveShowFullscreenButton`, and
/// `effectiveShowHelpButton` (which combine the user flags
/// with the relevant `PlotInteraction.enable*` settings).
///
/// To fully replace the dock's contents, pass [customItems]. When
/// non-null and non-empty, the built-in items are skipped
/// entirely — the dock renders your list in order, spaced with
/// [ControlDockStyle.buttonSpacing], with no dividers.
class ControlDock extends StatelessWidget {
  /// Resolved plot config for reading style and interaction flags.
  final ResolvedConfig config;

  /// Current viewport state (used to disable zoom buttons at limits).
  final PanZoom panZoom;

  /// Whether the plot is currently fullscreen.
  final bool isFullscreen;

  /// Optional cursor signal the dock listens to so the cursor
  /// defers to the outer plot's grab cursor during pan/zoom.
  final ValueListenable<MouseCursor>? cursorSignal;

  /// Called when the zoom-in button is tapped.
  final VoidCallback onZoomIn;

  /// Called when the zoom-out button is tapped.
  final VoidCallback onZoomOut;

  /// Called when the reset-view button is tapped.
  final VoidCallback onResetView;

  /// Called when the fit-to-data (Home) button is tapped.
  final VoidCallback onFitToData;

  /// Overrides the reset button's enabled state. When null (default),
  /// the button enables on dirty pan/zoom. The plot passes an explicit
  /// value that also covers bounds drift after fitToData (position is
  /// identity there, yet Reset still has work to do).
  final bool? resetEnabled;

  /// Called when the fullscreen toggle button is tapped.
  final VoidCallback onToggleFullscreen;

  /// Called when the help (?) button is tapped.
  final VoidCallback onToggleHelp;

  /// Optional user-supplied list of dock items. When non-null, the
  /// default zoom/fullscreen/help items are hidden and the dock
  /// renders only the items here — except in fullscreen, where an
  /// exit-fullscreen button is force-appended when the list has none
  /// (otherwise the user is trapped without a way out except the
  /// system back button).
  final List<PlotDockItem>? customItems;

  /// Creates a control dock bound to [config]/[panZoom] callbacks.
  const ControlDock({
    super.key,
    required this.config,
    required this.panZoom,
    required this.isFullscreen,
    this.cursorSignal,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onResetView,
    required this.onFitToData,
    this.resetEnabled,
    required this.onToggleFullscreen,
    required this.onToggleHelp,
    this.customItems,
  });

  @override
  Widget build(BuildContext context) {
    final loc = PlotLocalizations.of(context);
    final items = customItems == null ? _builtInItems(loc) : _customItems(loc);
    if (items.isEmpty) return const SizedBox.shrink();
    final style = config.theme.controlDock;
    final panel = skipOpacityWhenOpaque(
      opacity: style.opacity,
      // Tab goes through the buttons before it leaves them.
      child: FocusTraversalGroup(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Takes only the taps, so that a drag from here still moves the plot.
          // It is nothing that a screen reader should offer.
          excludeFromSemantics: true,
          onTapDown: (_) {},
          child: Container(
            padding: style.padding,
            decoration: BoxDecoration(
              color: style.backgroundColor,
              border: Border.all(
                color: style.borderColor,
                width: style.borderWidth,
              ),
              borderRadius: BorderRadius.circular(style.borderRadius),
              boxShadow: shadcnOverlayShadows(style.backgroundColor),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _buttons(items, style, constraints.biggest),
            ),
          ),
        ),
      ),
    );
    return CoversCanvas(child: panel);
  }

  List<PlotDockItem> _builtInItems(PlotLocalizations loc) {
    final showZoom = config.effectiveShowZoomControls;
    // The tooltips teach the keys.
    final keyboard = config.interaction.enableKeyboard;
    String? key(String key) => keyboard ? key : null;
    final zoom = [
      if (showZoom) ...[
        PlotDockItem(
          icon: Icons.add,
          onPressed: onZoomIn,
          enabled: canZoomIn(config, panZoom),
          tooltip: loc.dockZoomIn,
          shortcut: key('+'),
        ),
        PlotDockItem(
          icon: Icons.remove,
          onPressed: onZoomOut,
          enabled: canZoomOut(config, panZoom),
          tooltip: loc.dockZoomOut,
          shortcut: key('-'),
        ),
      ],
    ];
    final view = [
      if (showZoom)
        PlotDockItem(
          icon: Icons.refresh,
          onPressed: onResetView,
          enabled:
              resetEnabled ??
              (panZoom.panX != 0 || panZoom.panY != 0 || panZoom.zoom != 1),
          tooltip: loc.dockResetView,
          shortcut: key('R'),
        ),
      if (config.effectiveShowFitButton)
        PlotDockItem(
          icon: Icons.home,
          onPressed: onFitToData,
          tooltip: loc.dockFitToData,
        ),
      if (isFullscreen || config.effectiveShowFullscreenButton)
        _fullscreenItem(loc),
    ];
    final help = [
      if (config.effectiveShowHelpButton)
        PlotDockItem(
          icon: Icons.help_outline,
          onPressed: onToggleHelp,
          tooltip: loc.dockHelp,
          shortcut: key('?'),
        ),
    ];
    final groups = [zoom, view, help].where((group) => group.isNotEmpty);
    return [
      for (final (i, group) in groups.indexed) ...[
        if (i > 0) const PlotDockItem.divider(),
        ...group,
      ],
    ];
  }

  PlotDockItem _fullscreenItem(PlotLocalizations loc) => PlotDockItem(
    icon: isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
    onPressed: onToggleFullscreen,
    tooltip: isFullscreen ? loc.dockExitFullscreen : loc.dockFullscreen,
  );

  /// The host's items, and in fullscreen a way out where they have none.
  List<PlotDockItem> _customItems(PlotLocalizations loc) {
    final items = customItems!;
    final needsExit =
        isFullscreen &&
        items.isNotEmpty &&
        !items.any(
          (item) =>
              item is PlotDockButton && item.icon == Icons.fullscreen_exit,
        );
    return [
      ...items,
      if (needsExit) ...[const PlotDockItem.divider(), _fullscreenItem(loc)],
    ];
  }

  /// A divider brings its own room.
  static double _gapAbove(
    List<PlotDockItem> items,
    int i,
    ControlDockStyle style,
  ) => i == 0 || items[i - 1].isDivider ? 0 : style.buttonSpacing;

  /// The smallest a button gets by itself, and the smallest one that is still
  /// better than a second column.
  static const _smallest = 32.0, _handy = 40.0;

  /// The buttons in one column or, in a low plot, in as many as it needs.
  ///
  /// They are as large as the platform wants them, or as the plot has room for.
  Widget _buttons(List<PlotDockItem> items, ControlDockStyle style, Size room) {
    final fixed = style.buttonSize;
    final wanted = fixed ?? math.max(_smallest, minTouchTarget);
    final count = items.whereType<PlotDockButton>().length;
    if (count == 0) return _column(items, style, wanted);

    final besides = _heightBesidesButtons(items, style);
    if (besides + count * wanted <= room.height) {
      return _column(items, style, wanted);
    }
    if (fixed != null) return _columns(items, style, fixed, room.height);

    final inOneColumn = ((room.height - besides) / count).floorToDouble();
    if (inOneColumn >= math.min(_handy, wanted)) {
      return _column(items, style, inOneColumn);
    }
    var size = wanted;
    while (size > _smallest &&
        _columnsFor(count, style, size, room.height) *
                (size + style.buttonSpacing) >
            room.width / 3) {
      size--;
    }
    return _columns(items, style, size, room.height);
  }

  static double _heightBesidesButtons(
    List<PlotDockItem> items,
    ControlDockStyle style,
  ) {
    var height = 0.0;
    for (final (i, item) in items.indexed) {
      height += switch (item) {
        PlotDockDivider() =>
          style.dividerHeight + style.dividerPadding.vertical,
        PlotDockButton() => _gapAbove(items, i, style),
      };
    }
    return height;
  }

  static int _columnsFor(
    int count,
    ControlDockStyle style,
    double size,
    double height,
  ) {
    final spacing = style.buttonSpacing;
    final fitting = math.max(1, (height + spacing) ~/ (size + spacing));
    return (count / fitting).ceil();
  }

  Widget _column(
    List<PlotDockItem> items,
    ControlDockStyle style,
    double size,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, item) in items.indexed)
        switch (item) {
          PlotDockDivider() => _DockDivider(style: style),
          PlotDockButton() => Padding(
            padding: EdgeInsets.only(top: _gapAbove(items, i, style)),
            child: _button(item, style, size),
          ),
        },
    ],
  );

  Widget _columns(
    List<PlotDockItem> items,
    ControlDockStyle style,
    double size,
    double height,
  ) {
    final buttons = items.whereType<PlotDockButton>().toList();
    final columns = _columnsFor(buttons.length, style, size, height);
    final rows = (buttons.length / columns).ceil();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: style.buttonSpacing,
        children: [
          for (var i = 0; i < buttons.length; i += rows)
            Column(
              mainAxisSize: MainAxisSize.min,
              spacing: style.buttonSpacing,
              children: [
                for (final item in buttons.skip(i).take(rows))
                  _button(item, style, size),
              ],
            ),
        ],
      ),
    );
  }

  Widget _button(PlotDockButton item, ControlDockStyle style, double size) =>
      _DockButton(
        item: item,
        style: style,
        size: size,
        focusColor: config.theme.focusColor,
        cursorSignal: cursorSignal,
      );
}

class _DockDivider extends StatelessWidget {
  final ControlDockStyle style;

  const _DockDivider({required this.style});

  @override
  Widget build(BuildContext context) {
    // The dock is a vertical Column, so the divider is a horizontal
    // strip: full button width (dividerWidth) by hairline height
    // (dividerHeight). The names read oddly (width > height) but the
    // axis is correct — a vertical strip would read as a button.
    return Padding(
      padding: style.dividerPadding,
      child: Container(
        height: style.dividerHeight,
        width: style.dividerWidth,
        color: style.borderColor,
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  final PlotDockButton item;
  final ControlDockStyle style;
  final double size;
  final Color focusColor;
  final ValueListenable<MouseCursor>? cursorSignal;

  const _DockButton({
    required this.item,
    required this.style,
    required this.size,
    required this.focusColor,
    this.cursorSignal,
  });

  @override
  Widget build(BuildContext context) {
    final button = OverlayButton(
      label: item.tooltip,
      onPressed: item.enabled ? item.onPressed : null,
      focusColor: focusColor,
      borderRadius: style.buttonBorderRadius,
      cursorSignal: cursorSignal,
      builder: (context, state) => SizedBox.square(
        dimension: size,
        child: AnimatedContainer(
          duration: style.hoverDuration,
          decoration: BoxDecoration(
            color: state.isPressed
                ? shadcnPressedSurface(style.backgroundColor)
                : state.isHovered
                ? style.hoverColor
                : Colors.transparent,
            borderRadius: BorderRadius.circular(style.buttonBorderRadius),
          ),
          child: Icon(
            item.icon,
            color: item.enabled ? style.iconColor : style.disabledIconColor,
            size: style.iconSize ?? (size < ControlDock._handy ? 15 : 20),
          ),
        ),
      ),
    );
    if (item.tooltip.isEmpty) return button;
    return Tooltip(
      message: switch (item.shortcut) {
        null => item.tooltip,
        final key => '${item.tooltip} ($key)',
      },
      // The button says it already.
      excludeFromSemantics: true,
      waitDuration: style.tooltipDuration,
      preferBelow: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: shadcnTooltipDecoration(style.backgroundColor),
      textStyle: shadcnTooltipTextStyle(style.backgroundColor),
      child: button,
    );
  }
}

/// Whether the dock can zoom in without hitting a configured limit.
bool canZoomIn(ResolvedConfig config, PanZoom panZoom) =>
    config.interaction.unboundedZoom ||
    panZoom.zoom < config.interaction.maxZoom;

/// Whether the dock can zoom out without hitting a configured limit.
bool canZoomOut(ResolvedConfig config, PanZoom panZoom) =>
    config.interaction.unboundedZoom ||
    panZoom.zoom > config.interaction.minZoom;
