import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('TextSeries.substituteValues adversarial', () {
    test('non-finite values never reach integer conversion', () {
      for (final value in [
        double.infinity,
        double.negativeInfinity,
        double.nan,
      ]) {
        expect(
          () => TextSeries.substituteValues(r'a = ${a}', {'a': value}),
          returnsNormally,
        );
      }
      expect(
        TextSeries.substituteValues(r'a = ${a}', {'a': double.infinity}),
        'a = ∞',
      );
      expect(
        TextSeries.substituteValues(r'a = ${a}', {'a': double.nan}),
        'a = NaN',
      );
    });
  });

  group('TextSeries.substituteValues', () {
    test('substitutes known keys', () {
      expect(TextSeries.substituteValues(r'a = ${a}', {'a': 2.0}), 'a = 2');
    });

    test('substitutes multiple keys in one string', () {
      expect(
        TextSeries.substituteValues(r'a = ${a}, b = ${b}', {
          'a': 2.0,
          'b': 3.5,
        }),
        'a = 2, b = 3.5',
      );
    });

    test('integer-valued doubles print without decimal', () {
      expect(TextSeries.substituteValues(r'n = ${n}', {'n': 5.0}), 'n = 5');
    });

    test('non-integer doubles use the default toString', () {
      expect(TextSeries.substituteValues(r'x = ${x}', {'x': 1.5}), 'x = 1.5');
    });

    test('unknown keys are left intact for visibility', () {
      expect(
        TextSeries.substituteValues(r'a = ${a}, missing = ${missing}', {
          'a': 1.0,
        }),
        r'a = 1, missing = ${missing}',
      );
    });

    test('empty text returns empty', () {
      expect(TextSeries.substituteValues('', {'a': 1.0}), '');
    });

    test('empty values map returns text unchanged', () {
      expect(TextSeries.substituteValues(r'a = ${a}', const {}), r'a = ${a}');
    });

    test('no markers returns text unchanged', () {
      expect(
        TextSeries.substituteValues('plain text', {'a': 1.0}),
        'plain text',
      );
    });

    test('whitespace inside braces is tolerated', () {
      expect(TextSeries.substituteValues(r'${ a }', {'a': 7.0}), '7');
    });

    test('underscore and dollar identifiers are accepted', () {
      expect(
        TextSeries.substituteValues(r'${my_var} ${_priv} ${weird$name}', {
          'my_var': 1.0,
          '_priv': 2.0,
          r'weird$name': 3.0,
        }),
        '1 2 3',
      );
    });
  });

  group('TextSeries.substitutions', () {
    test('null by default; resolvedText returns text unchanged', () {
      final s = TextSeries(text: r'a = ${a}', position: PlotPoint('0', '0'));
      expect(s.substitutions, isNull);
      expect(s.resolvedText(), r'a = ${a}');
    });

    test('resolvedText applies substitutions', () {
      final s = TextSeries(
        text: r'a = ${a}',
        position: PlotPoint('0', '0'),
        substitutions: {'a': 2.5},
      );
      expect(s.resolvedText(), 'a = 2.5');
    });
  });
}
