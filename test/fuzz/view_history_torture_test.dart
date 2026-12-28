// Property tests for undo/redo history.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/view_history.dart';

void main() {
  final random = math.Random(20261206);

  test('history invariants hold across random operations', () {
    final history = ViewHistory();
    for (var i = 0; i < 2000; i++) {
      switch (random.nextInt(4)) {
        case 0:
          history.record((
            bounds: ViewportSpec.square(1 + random.nextInt(3).toDouble()),
            panZoom: PanZoom(
              zoom: 0.5 + random.nextDouble() * 4,
              panX: random.nextDouble() * 10 - 5,
              panY: random.nextDouble() * 10 - 5,
            ),
          ));
        case 1:
          history.undo();
        case 2:
          history.redo();
        case 3:
          if (random.nextInt(50) == 0) history.clear();
      }
      expect(history.length <= ViewHistory.maxSize, isTrue);
      expect(history.redoLength <= ViewHistory.maxSize, isTrue);
      expect(history.canUndo == (history.length >= 2), isTrue);
      expect(history.canRedo == (history.redoLength > 0), isTrue);
    }
  });

  test('duplicate records clear redo and do not grow the stack', () {
    final history = ViewHistory();
    const bounds = ViewportSpec();
    const a = (bounds: bounds, panZoom: PanZoom());
    const b = (bounds: bounds, panZoom: PanZoom(zoom: 2, panX: 1, panY: 1));
    history.record(a);
    history.record(b);
    expect(history.undo(), a);
    expect(history.canRedo, isTrue);
    history.record(b);
    expect(history.canRedo, isFalse);
    expect(history.current, b);
  });
}
