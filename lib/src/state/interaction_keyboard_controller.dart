// Keyboard gesture routing for [InteractionHandler]. Part of the same
// library as the pointer-flow controllers; private fields are reached
// directly, so moving these methods changes no behavior.
part of 'interaction_handler.dart';

/// Keyboard gesture routing for [InteractionHandler]. Part of the
/// same library as the pointer-flow controllers; private fields are
/// reached directly, so moving these methods changes no behavior.
extension InteractionKeyboardExt on InteractionHandler {
  /// Handles the keyboard shortcuts that `doc/interactivity.md` lists.
  ///
  /// Every other key is [KeyEventResult.ignored], so that Tab, text fields and
  /// the shortcuts of the browser and the app keep working.
  KeyEventResult onKeyEvent(KeyEvent event, Size? size) {
    final interaction = _config.interaction;
    if (!interaction.enableKeyboard || size == null || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final isRepeat = event is KeyRepeatEvent;
    final key = event.logicalKey;

    if (_isCtrlHeld() || _isAltHeld()) {
      final undoRedo = onUndoRedo;
      if (undoRedo == null || _isAltHeld()) return KeyEventResult.ignored;
      if (key == LogicalKeyboardKey.keyZ) {
        undoRedo(_isShiftHeld());
      } else if (key == LogicalKeyboardKey.keyY) {
        undoRedo(true);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }

    final (int, int)? arrow = switch (key) {
      LogicalKeyboardKey.arrowLeft => (-1, 0),
      LogicalKeyboardKey.arrowRight => (1, 0),
      LogicalKeyboardKey.arrowUp => (0, 1),
      LogicalKeyboardKey.arrowDown => (0, -1),
      _ => null,
    };
    if (arrow != null) {
      if (!interaction.enablePan) return KeyEventResult.ignored;
      moveView(arrow.$1, arrow.$2, size);
      return KeyEventResult.handled;
    }

    // The character is what the user means on any keyboard layout. The key
    // stands in where the platform sends none.
    switch (event.character) {
      case '+' || '=':
        return _zoomByKey(_viewportManager.zoomIn);
      case '-' || '_':
        return _zoomByKey(_viewportManager.zoomOut);
      case '?':
        if (!isRepeat) onToggleHelp?.call();
        return KeyEventResult.handled;
      case '[' || ']':
        return _cyclePoiByKey(event.character == ']');
    }
    switch (key) {
      case LogicalKeyboardKey.equal ||
          LogicalKeyboardKey.add ||
          LogicalKeyboardKey.numpadAdd:
        return _zoomByKey(_viewportManager.zoomIn);
      case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract:
        return _zoomByKey(_viewportManager.zoomOut);
      case LogicalKeyboardKey.question:
        if (!isRepeat) onToggleHelp?.call();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.bracketLeft || LogicalKeyboardKey.bracketRight:
        return _cyclePoiByKey(key == LogicalKeyboardKey.bracketRight);
      case LogicalKeyboardKey.keyR
          when interaction.enablePan || interaction.enableZoom:
        if (!isRepeat) _resetViewport();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.escape
          when !isRepeat && (onDismiss?.call() ?? false):
        return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Moves the view by a twentieth of what it shows, [sideways] and [up] being
  /// -1, 0 or 1.
  void moveView(int sideways, int up, Size size) {
    final from = _viewportManager.destination;
    final ctx = PlotRenderContext(_config, from, size);
    _viewportManager.animateTo(
      from.copyWith(
        panX: from.panX + sideways * ctx.worldRangeX / 20,
        panY: from.panY + up * ctx.worldRangeY / 20,
      ),
    );
  }

  KeyEventResult _zoomByKey(void Function() zoom) {
    if (!_config.interaction.enableZoom) return KeyEventResult.ignored;
    zoom();
    return KeyEventResult.handled;
  }

  /// Tab is left to the focus, so brackets step through the points of interest.
  KeyEventResult _cyclePoiByKey(bool forward) {
    final cycle = onCyclePoi;
    if (cycle == null) return KeyEventResult.ignored;
    cycle(forward);
    return KeyEventResult.handled;
  }

  /// Whether Ctrl, or Cmd on a Mac, is held.
  bool _isCtrlHeld() =>
      _isHeld((k) => k.isControlPressed) || _isHeld((k) => k.isMetaPressed);

  bool _isShiftHeld() => _isHeld((k) => k.isShiftPressed);

  bool _isAltHeld() => _isHeld((k) => k.isAltPressed);

  /// Some platforms have no keyboard state and throw. No key is held there.
  bool _isHeld(bool Function(HardwareKeyboard keyboard) test) {
    try {
      return test(HardwareKeyboard.instance);
    } catch (e) {
      if (kDebugMode) debugPrint('plotter: no keyboard state: $e');
      return false;
    }
  }
}
