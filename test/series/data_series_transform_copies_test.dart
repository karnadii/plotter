import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// `DataSeriesTransform.applyAll` returns an
/// unmodifiable list in both lanes. Identity returns an equal
/// unmodifiable copy — never an alias — so a caller-side mutation of
/// the series list cannot corrupt a sampled frame that sampling or
/// rendering still retains.
void main() {
  group('transform aliasing contract', () {
    test('identity returns an unmodifiable copy, not an alias', () {
      const transform = DataSeriesTransform();
      expect(transform.isIdentity, isTrue);
      final points = [const Offset(1, 2), const Offset(3, 4)];
      final out = transform.applyAll(points);
      expect(identical(out, points), isFalse);
      expect(out, points);
      expect(() => out.add(const Offset(0, 0)), throwsUnsupportedError);
    });

    test('non-identity returns an unmodifiable transformed copy', () {
      const transform = DataSeriesTransform(translation: Offset(1, 1));
      final points = [const Offset(1, 2)];
      final out = transform.applyAll(points);
      expect(identical(out, points), isFalse);
      expect(out, [const Offset(2, 3)]);
      expect(() => out.add(const Offset(0, 0)), throwsUnsupportedError);
      // Source untouched.
      expect(points, [const Offset(1, 2)]);
    });
  });
}
