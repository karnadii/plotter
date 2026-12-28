import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../core/touch_target.dart';
import '../../l10n/plot_localizations.dart';
import '../../rendering/resolved_config.dart';
import '../../style/help_overlay_style.dart';
import '../../style/plot_overlay_position.dart';
import 'overlay_button.dart';
import 'overlay_chrome.dart';

part 'help_overlay_widgets_part.dart';

/// The dialog that says how to use the plot: the gestures on a phone or tablet,
/// the keys and the mouse on a computer, and both on a tablet with a mouse.
///
/// While it is open the keyboard and a screen reader stay in it.
///
/// It lists only what this plot allows. The `?` button, the `?` key and
/// `PlotController.setHelpOverlayVisible` open it. `Esc`, the close button and
/// a tap beside it close it.
class HelpOverlay extends StatefulWidget {
  /// The look and what the plot allows.
  final ResolvedConfig config;

  /// Closes the dialog.
  final VoidCallback onClose;

  /// Whether undo and redo work here.
  final bool showUndoRedo;

  /// Whether the plot has points the reader can move.
  final bool showDraggablePoints;

  /// Creates the help dialog.
  const HelpOverlay({
    super.key,
    required this.config,
    required this.onClose,
    this.showUndoRedo = true,
    this.showDraggablePoints = true,
  });

  @override
  State<HelpOverlay> createState() => _HelpOverlayState();
}

class _HelpOverlayState extends State<HelpOverlay> {
  final _scope = FocusScopeNode(debugLabel: 'plot help');
  final _closeFocus = FocusNode();

  /// A phone or tablet does not tell whether it has a keyboard, but a key that
  /// opens this does.
  late final bool _openedByKey;

  /// Whether the plot is used with fingers first.
  static bool get _isTouch => minTouchTarget > 0;

  ResolvedConfig get config => widget.config;

  @override
  void initState() {
    super.initState();
    _openedByKey = HardwareKeyboard.instance.logicalKeysPressed.isNotEmpty;
    _closeFocus.requestFocus();
  }

  @override
  void dispose() {
    _closeFocus.dispose();
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlockSemantics(
    child: FocusScope(node: _scope, child: _dialog(context)),
  );

  Widget _dialog(BuildContext context) {
    final onClose = widget.onClose;
    final loc = PlotLocalizations.of(context);
    final style = config.theme.helpOverlay;
    return SizedBox.expand(
      child: Semantics(
        container: true,
        // A screen reader goes to the dialog when it opens, and says its name.
        scopesRoute: true,
        namesRoute: true,
        label: loc.helpDialogTitle,
        explicitChildNodes: true,
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: onClose,
          onScaleStart: (_) {},
          child: ColoredBox(
            color: style.barrierColor,
            child: Align(
              alignment: switch (style.position) {
                AnchoredPosition(:final alignment) => alignment,
                FollowingPosition() => Alignment.center,
              },
              child: GestureDetector(
                excludeFromSemantics: true,
                // A tap on the dialog itself must not close it.
                onTap: () {},
                child: Container(
                  margin: style.margin,
                  constraints: const BoxConstraints(maxWidth: 320),
                  decoration: BoxDecoration(
                    color: style.backgroundColor,
                    border: Border.all(
                      color: style.borderColor,
                      width: style.borderWidth,
                    ),
                    borderRadius: BorderRadius.circular(style.borderRadius),
                    boxShadow: shadcnOverlayShadows(
                      style.backgroundColor,
                      elevated: true,
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: style.padding,
                    child: ListenableBuilder(
                      listenable: RendererBinding.instance.mouseTracker,
                      builder: (context, _) => Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _HelpHeader(
                            loc: loc,
                            style: style,
                            onClose: onClose,
                            focusColor: config.theme.focusColor,
                            closeFocus: _closeFocus,
                          ),
                          Divider(
                            height: style.dividerHeight,
                            thickness: style.dividerThickness,
                            color: style.dividerColor ?? style.borderColor,
                          ),
                          ..._sections(loc, style),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(PlotLocalizations loc, HelpOverlayStyle style) {
    final hasMouse =
        !_isTouch || RendererBinding.instance.mouseTracker.mouseIsConnected;
    return [
      if (_isTouch)
        _HelpSection(
          title: loc.helpTouchSectionTitle,
          rows: _pointerRows(loc, touch: true),
          style: style,
        ),
      if (hasMouse)
        _HelpSection(
          title: loc.helpMouseSectionTitle,
          rows: _pointerRows(loc, touch: false),
          style: style,
        ),
      if ((hasMouse || _openedByKey) && config.interaction.enableKeyboard)
        _HelpSection(
          title: loc.helpKeyboardSectionTitle,
          rows: _keyRows(loc),
          style: style,
        ),
    ];
  }

  List<_HelpRow> _pointerRows(PlotLocalizations loc, {required bool touch}) {
    final interaction = config.interaction;
    return [
      if (interaction.enablePan)
        _HelpRow(loc.helpPanAction, how: loc.helpDragHint),
      if (interaction.enableZoom && (touch || interaction.enableScrollZoom))
        _HelpRow(
          loc.helpZoomAction,
          how: touch ? loc.helpPinchHint : loc.helpScrollHint,
        ),
      if (!touch && interaction.enableZoom && interaction.enableZoomToRect)
        _HelpRow(
          loc.helpZoomToAreaAction,
          keys: const ['Shift'],
          how: loc.helpDragHint,
        ),
      if (interaction.enableZoom)
        _HelpRow(
          loc.helpResetAction,
          how: touch ? loc.helpDoubleTapHint : loc.helpDoubleClickHint,
        ),
      _HelpRow(
        loc.helpSelectAction,
        how: touch ? loc.helpTapHint : loc.helpClickHint,
      ),
      // With a finger, every tap adds one.
      if (!touch && interaction.enableMultiSelect)
        _HelpRow(
          loc.helpSelectMoreAction,
          keys: const ['Shift'],
          how: loc.helpClickHint,
        ),
      if (widget.showDraggablePoints)
        _HelpRow(loc.helpMovePointAction, how: loc.helpDragPointHint),
    ];
  }

  static const _arrows = ['\u2190', '\u2191', '\u2192', '\u2193'];

  List<_HelpRow> _keyRows(PlotLocalizations loc) {
    final interaction = config.interaction;
    final isApple =
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final command = isApple ? '\u2318' : 'Ctrl';
    return [
      if (interaction.enablePan) _HelpRow(loc.helpPanAction, keys: _arrows),
      if (widget.showDraggablePoints)
        _HelpRow(loc.helpMovePointAction, keys: const ['Tab', ..._arrows]),
      if (interaction.enableZoom)
        _HelpRow(loc.helpZoomAction, keys: const ['+', '\u2212']),
      _HelpRow(loc.helpResetAction, keys: const ['R']),
      _HelpRow(loc.helpPoiCycleAction, keys: const ['[', ']']),
      if (widget.showUndoRedo) ...[
        _HelpRow(loc.helpUndoAction, keys: [command, 'Z']),
        _HelpRow(loc.helpRedoAction, keys: [command, 'Shift', 'Z']),
      ],
      _HelpRow(loc.dockHelp, keys: const ['?']),
      _HelpRow(loc.closeButton, keys: const ['Esc']),
    ];
  }
}
