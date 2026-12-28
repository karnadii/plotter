part of 'plot.dart';

/// Wraps a child in a [MouseRegion] that follows a cursor signal, so hover
/// callbacks and the pointer icon update without rebuilding the whole plot.
class _CursorRegion extends StatelessWidget {
  final Widget child;
  final void Function(PointerHoverEvent)? onHover;
  final void Function(PointerExitEvent)? onExit;
  final ValueListenable<MouseCursor>? cursorSignal;

  const _CursorRegion({
    this.onHover,
    this.onExit,
    this.cursorSignal,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (cursorSignal != null) {
      return ListenableBuilder(
        listenable: cursorSignal!,
        builder: (context, _) => MouseRegion(
          cursor: cursorSignal!.value,
          onHover: onHover,
          onExit: onExit,
          child: child,
        ),
      );
    }
    return MouseRegion(onHover: onHover, onExit: onExit, child: child);
  }
}

/// Absorbs taps over chrome widgets so pans do not reach the plot,
/// without surfacing as screen-reader actions of their own.
class _BlockGestures extends StatelessWidget {
  final Widget child;

  const _BlockGestures({required this.child});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // The empty handlers only absorb gestures so pans over the wrapped
      // chrome don't reach the plot. excludeFromSemantics drops just this
      // detector's synthesized tap while the child's own
      // Semantics (dock buttons, legend rows) stay.
      excludeFromSemantics: true,
      onTap: () {},
      child: child,
    );
  }
}
