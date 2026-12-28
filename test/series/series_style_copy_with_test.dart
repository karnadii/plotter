import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// `SeriesStyle.copyWith` uses typed nullable parameters plus explicit
/// `bool clear<Field> = false` flags — explicit `null` keeps the previous
/// value (so forwarding nullable variables doesn't accidentally wipe fields),
/// `clearShowPois: true` resets nullable fields to `null`, and wrong types
/// are rejected at compile time instead of coercing.
void main() {
  group('SeriesStyle copyWith typed clear* contract', () {
    test('null preserves non-nullable bool without throwing', () {
      const base = SeriesStyle(showIntersections: false);
      expect(base.copyWith(showIntersections: null).showIntersections, isFalse);
      expect(
        base
            .copyWith(showIntersections: true)
            .copyWith(showIntersections: null)
            .showIntersections,
        isTrue,
      );
    });

    test(
      'showPois is tri-state: clearShowPois clears back to "follow the plot"',
      () {
        const on = SeriesStyle(showPois: true);
        expect(on.copyWith(clearShowPois: true).showPois, isNull);
        expect(
          on.copyWith(showPois: null).showPois,
          isTrue,
          reason: 'null/omitted keeps it',
        );
        expect(on.copyWith(showPois: false).showPois, isFalse);
      },
    );

    test('bools round-trip normally', () {
      const base = SeriesStyle();
      expect(base.copyWith(showPois: true).showPois, isTrue);
      expect(base.copyWith(showIntersections: true).showIntersections, isTrue);
      expect(base.copyWith().showPois, isNull, reason: 'unset by default');
    });
  });
}
