import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'overlay_chrome.dart';

/// What is happening to an [OverlayButton].
typedef OverlayButtonState = ({bool isHovered, bool isPressed});

/// A button on top of the plot.
///
/// It works with a finger, a mouse, a key and a screen reader. A press with a
/// finger or the mouse leaves the keyboard focus where it is, so that the keys
/// of the plot keep working.
class OverlayButton extends StatefulWidget {
  /// Creates a button that looks like what [builder] makes.
  const OverlayButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.focusColor,
    required this.builder,
    this.borderRadius = 6,
    this.isSelected,
    this.cursorSignal,
    this.focusNode,
  });

  /// What a screen reader says.
  final String label;

  /// What the button does, or null when it is off.
  final VoidCallback? onPressed;

  /// The ring around the button while the keyboard is on it.
  final Color focusColor;

  /// The corners of that ring.
  final double borderRadius;

  /// For a button that switches something on and off: whether it is on.
  final bool? isSelected;

  /// The pointer of the plot, which goes on while the plot is dragged.
  final ValueListenable<MouseCursor>? cursorSignal;

  /// The focus of the button, for a widget that moves it there.
  final FocusNode? focusNode;

  /// Draws the button.
  final Widget Function(BuildContext context, OverlayButtonState state) builder;

  @override
  State<OverlayButton> createState() => _OverlayButtonState();
}

class _OverlayButtonState extends State<OverlayButton> {
  FocusNode? _ownNode;
  bool _isHovered = false;
  bool _isPressed = false;
  bool _showsFocus = false;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  late final Map<Type, Action<Intent>> _actions = {
    ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _onKey),
    ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
      onInvoke: _onKey,
    ),
  };

  Object? _onKey(Intent intent) {
    widget.onPressed?.call();
    return null;
  }

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onPressed,
      onTapDown: isEnabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: isEnabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: isEnabled ? () => setState(() => _isPressed = false) : null,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: _showsFocus
              ? Border.all(color: widget.focusColor, width: 2)
              : null,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
        child: widget.builder(context, (
          isHovered: _isHovered && isEnabled,
          isPressed: _isPressed && isEnabled,
        )),
      ),
    );
    final cursor = isEnabled
        ? SystemMouseCursors.click
        : SystemMouseCursors.forbidden;
    return ListenableBuilder(
      listenable: Listenable.merge([_node, widget.cursorSignal]),
      builder: (context, _) => Semantics(
        container: true,
        button: true,
        enabled: isEnabled,
        selected: widget.isSelected,
        focusable: isEnabled,
        focused: isEnabled ? _node.hasPrimaryFocus : null,
        label: widget.label,
        // The label says it all, whatever the button looks like.
        excludeSemantics: true,
        onTap: widget.onPressed,
        onFocus: isEnabled && defaultTargetPlatform != TargetPlatform.iOS
            ? _node.requestFocus
            : null,
        child: FocusableActionDetector(
          enabled: isEnabled,
          focusNode: _node,
          actions: _actions,
          mouseCursor: widget.cursorSignal?.value == SystemMouseCursors.grabbing
              ? MouseCursor.defer
              : cursor,
          onShowFocusHighlight: (shown) => setState(() => _showsFocus = shown),
          onShowHoverHighlight: (shown) => setState(() => _isHovered = shown),
          child: button,
        ),
      ),
    );
  }
}

/// The button that closes a dialog or a card on the plot.
class OverlayCloseButton extends StatelessWidget {
  /// Creates a close button that is [size] wide and high.
  const OverlayCloseButton({
    super.key,
    required this.label,
    required this.size,
    required this.iconSize,
    required this.iconColor,
    required this.surfaceColor,
    required this.focusColor,
    required this.onPressed,
    this.focusNode,
  });

  /// What a screen reader says.
  final String label;

  /// The size of what can be pressed.
  final double size;

  /// The size of the cross.
  final double iconSize;

  /// The color of the cross.
  final Color iconColor;

  /// The color of what the button is on.
  final Color surfaceColor;

  /// The ring around the button while the keyboard is on it.
  final Color focusColor;

  /// Closes it.
  final VoidCallback onPressed;

  /// The focus of the button, for a widget that moves it there.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => OverlayButton(
    label: label,
    onPressed: onPressed,
    focusColor: focusColor,
    focusNode: focusNode,
    builder: (context, state) => SizedBox.square(
      dimension: size,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: state.isHovered || state.isPressed
              ? shadcnMutedSurface(surfaceColor)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(Icons.close, size: iconSize, color: iconColor),
      ),
    ),
  );
}
