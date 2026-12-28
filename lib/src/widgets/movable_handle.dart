import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../core/touch_target.dart';
import '../l10n/plot_localizations.dart';

/// A step to the left or right and up or down, each -1, 0 or 1.
typedef PlotStep = ({int x, int y});

/// The step of an arrow [key], or null for another key.
PlotStep? stepOf(LogicalKeyboardKey key) => switch (key) {
  LogicalKeyboardKey.arrowLeft => (x: -1, y: 0),
  LogicalKeyboardKey.arrowRight => (x: 1, y: 0),
  LogicalKeyboardKey.arrowUp => (x: 0, y: 1),
  LogicalKeyboardKey.arrowDown => (x: 0, y: -1),
  _ => null,
};

/// The four steps as actions of a screen reader.
Map<CustomSemanticsAction, VoidCallback> stepActions(
  PlotLocalizations loc,
  void Function(PlotStep step) onStep, {
  bool sideways = true,
  bool upAndDown = true,
}) => {
  if (sideways) ...{
    CustomSemanticsAction(label: loc.moveLeftAction): () =>
        onStep((x: -1, y: 0)),
    CustomSemanticsAction(label: loc.moveRightAction): () =>
        onStep((x: 1, y: 0)),
  },
  if (upAndDown) ...{
    CustomSemanticsAction(label: loc.moveUpAction): () => onStep((x: 0, y: 1)),
    CustomSemanticsAction(label: loc.moveDownAction): () =>
        onStep((x: 0, y: -1)),
  },
};

/// Says [text] to whoever uses a screen reader, where the platform can do that.
void announce(BuildContext context, String text) {
  if (!MediaQuery.supportsAnnounceOf(context)) return;
  SemanticsService.sendAnnouncement(
    View.of(context),
    text,
    Directionality.of(context),
  );
}

/// Makes something on the canvas that is dragged with a finger or the mouse
/// work with the arrow keys and a screen reader as well.
///
/// It takes no taps and no drags, so whatever is under it still gets them.
class MovableHandle extends StatefulWidget {
  /// Creates a handle around [center] on the canvas.
  const MovableHandle({
    super.key,
    required this.center,
    required this.size,
    this.shape = BoxShape.circle,
    required this.label,
    required this.value,
    required this.focusColor,
    required this.onStep,
    this.sideways = true,
    this.upAndDown = true,
  });

  /// Where it is.
  final Offset center;

  /// The size of what is drawn there. The ring goes around it.
  final Size size;

  /// The shape of that.
  final BoxShape shape;

  /// The name of what is moved.
  final String label;

  /// Where that is now, in words.
  final String value;

  /// The ring while the keyboard is on it.
  final Color focusColor;

  /// Whether it goes to the left and right.
  final bool sideways;

  /// Whether it goes up and down.
  final bool upAndDown;

  /// Moves it, by a tenth of the usual step when `isFine`, and returns where it
  /// is then, in words.
  final String? Function(PlotStep step, {required bool isFine}) onStep;

  @override
  State<MovableHandle> createState() => _MovableHandleState();
}

class _MovableHandleState extends State<MovableHandle> {
  final _node = FocusNode();

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final step = stepOf(event.logicalKey);
    final keys = HardwareKeyboard.instance;
    if (step == null ||
        event is KeyUpEvent ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed) {
      return KeyEventResult.ignored;
    }
    // A key that can't move it does not move the view instead.
    if (step.x == 0 ? widget.upAndDown : widget.sideways) {
      widget.onStep(step, isFine: keys.isShiftPressed);
    }
    return KeyEventResult.handled;
  }

  void _onAction(PlotStep step) {
    final now = widget.onStep(step, isFine: false);
    if (now != null) announce(context, now);
  }

  @override
  Widget build(BuildContext context) {
    final ring = widget.size + const Offset(10, 10);
    return Positioned.fromRect(
      rect: Rect.fromCenter(
        center: widget.center,
        width: math.max(ring.width, minTouchTarget),
        height: math.max(ring.height, minTouchTarget),
      ),
      child: ListenableBuilder(
        listenable: _node,
        builder: (context, _) => Semantics(
          container: true,
          label: widget.label,
          value: widget.value,
          focusable: true,
          focused: _node.hasPrimaryFocus,
          onFocus: defaultTargetPlatform == TargetPlatform.iOS
              ? null
              : _node.requestFocus,
          customSemanticsActions: stepActions(
            PlotLocalizations.of(context),
            _onAction,
            sideways: widget.sideways,
            upAndDown: widget.upAndDown,
          ),
          excludeSemantics: true,
          child: Focus(
            focusNode: _node,
            onKeyEvent: _onKey,
            child: Center(
              child: SizedBox.fromSize(
                size: ring,
                child: _node.hasPrimaryFocus
                    ? FocusRing(color: widget.focusColor, shape: widget.shape)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ring around whatever the keyboard is on.
class FocusRing extends StatelessWidget {
  /// Creates a ring as large as its parent.
  const FocusRing({
    super.key,
    required this.color,
    this.shape = BoxShape.rectangle,
  });

  /// Its color.
  final Color color;

  /// A circle or a rectangle.
  final BoxShape shape;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        border: Border.all(color: color, width: 2),
      ),
    ),
  );
}
