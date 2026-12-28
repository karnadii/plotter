import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/view_history.dart';
import 'package:plotter/src/state/view_position.dart';

/// The view with [zoom] in the bounds a plot has without a viewport.
ViewPosition at(double zoom) =>
    (bounds: const ViewportSpec(), panZoom: PanZoom(zoom: zoom));

void main() {
  group('ViewHistory', () {
    test('starts empty', () {
      final h = ViewHistory();
      expect(h.length, 0);
      expect(h.canUndo, isFalse);
      expect(h.canRedo, isFalse);
      expect(h.undo(), isNull);
      expect(h.redo(), isNull);
    });

    test('record stores the state', () {
      final h = ViewHistory();
      h.record(at(1.0));
      expect(h.length, 1);
      expect(
        h.canUndo,
        isFalse,
        reason: 'single entry has no prior to undo to',
      );
      expect(h.current, at(1.0));
    });

    test('record dedupes consecutive equal states', () {
      final h = ViewHistory();
      h.record(at(1.0));
      h.record(at(1.0));
      expect(h.length, 1);
    });

    test('record clears the redo stack', () {
      final h = ViewHistory();
      h.record(at(1.0));
      h.record(at(2.0));
      expect(h.undo(), at(1.0));
      expect(h.canRedo, isTrue);
      h.record(at(3.0));
      expect(
        h.canRedo,
        isFalse,
        reason: 'a new action must invalidate the redo stack',
      );
    });

    test('undo returns the prior state and pushes current to redo', () {
      final h = ViewHistory();
      h.record(at(1.0));
      h.record(at(2.0));
      h.record(at(3.0));
      expect(h.length, 3);
      expect(h.undo(), at(2.0));
      expect(h.length, 2);
      expect(h.canRedo, isTrue);
    });

    test('undo returns null with fewer than two entries', () {
      final h = ViewHistory();
      h.record(at(1.0));
      expect(h.undo(), isNull);
    });

    test('redo re-applies the most recently undone state', () {
      final h = ViewHistory();
      h.record(at(1.0));
      h.record(at(2.0));
      h.undo();
      expect(h.redo(), at(2.0));
      expect(h.canRedo, isFalse);
    });

    test('redo returns null with empty redo stack', () {
      final h = ViewHistory();
      h.record(at(1.0));
      expect(h.redo(), isNull);
    });

    test('clear drops both stacks', () {
      final h = ViewHistory();
      h.record(at(1.0));
      h.record(at(2.0));
      h.undo();
      expect(h.canRedo, isTrue);
      h.clear();
      expect(h.length, 0);
      expect(h.canUndo, isFalse);
      expect(h.canRedo, isFalse);
    });

    test('bounded by maxSize (oldest evicted)', () {
      final h = ViewHistory();
      for (int i = 0; i < ViewHistory.maxSize + 5; i++) {
        h.record(at(1.0 + i));
      }
      expect(h.length, ViewHistory.maxSize);
      // The oldest 5 entries are gone; the current is the last one.
      expect(h.current, at(1.0 + ViewHistory.maxSize + 4));
    });
  });
}
