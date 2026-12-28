import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('PlotDockItem', () {
    test('button item carries icon, callback, tooltip, enabled', () {
      var taps = 0;
      final item = PlotDockButton(
        icon: Icons.star,
        onPressed: () => taps++,
        tooltip: 'Star',
        enabled: false,
      );
      expect(item.isDivider, isFalse);
      expect(item.icon, Icons.star);
      expect(item.tooltip, 'Star');
      expect(item.enabled, isFalse);

      item.onPressed();
      expect(taps, 1);
    });

    test('divider item constructs PlotDockDivider', () {
      const item = PlotDockItem.divider();
      expect(item.isDivider, isTrue);
      expect(item, isA<PlotDockDivider>());
    });

    test('Equatable equality considers all fields', () {
      final a = PlotDockItem(icon: Icons.add, onPressed: _noop, tooltip: 'a');
      final b = PlotDockItem(icon: Icons.add, onPressed: _noop, tooltip: 'a');
      final c = PlotDockItem(icon: Icons.add, onPressed: _noop, tooltip: 'c');
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
      expect(
        const PlotDockItem.divider(),
        equals(const PlotDockItem.divider()),
      );
    });
  });
}

void _noop() {}
