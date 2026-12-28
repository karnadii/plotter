/// Kinds of [MathToken].
enum MathTokenKind {
  /// A decimal number.
  number,

  /// A name of a variable, constant or function.
  name,

  /// An operator, bracket or separator.
  symbol,

  /// The end of the text.
  end,
}

/// One word of a formula.
final class MathToken {
  /// Creates a token that starts at [offset] of the text.
  const MathToken(this.kind, this.text, this.offset, [this.value = 0]);

  /// What the token is.
  final MathTokenKind kind;

  /// The token as the grammar reads it: `*` also for a typed `×`.
  final String text;

  /// Where the token starts in the text.
  final int offset;

  /// Value of a [MathTokenKind.number].
  final double value;

  /// Whether this is the operator, bracket or separator [symbol].
  bool isSymbol(String symbol) =>
      kind == MathTokenKind.symbol && text == symbol;
}

/// How characters outside ASCII read. A superscript is handled apart, because
/// it also stands for the `^` before it.
const Map<String, String> _spelledSymbols = {
  '·': '*',
  '×': '*',
  '⋅': '*',
  '∗': '*',
  '÷': '/',
  '−': '-',
  '–': '-',
  '≤': '<=',
  '≥': '>=',
  '≠': '!=',
  '√': '√',
};

const Map<String, String> _spelledNames = {
  'π': 'pi',
  'θ': 'theta',
  'ϑ': 'theta',
  '∞': 'infinity',
};

const String _superscripts = '⁰¹²³⁴⁵⁶⁷⁸⁹';

const List<String> _symbols = [
  '<=',
  '>=',
  '==',
  '!=',
  '**',
  '+',
  '-',
  '*',
  '/',
  '%',
  '^',
  '!',
  '(',
  ')',
  '{',
  '}',
  ',',
  ';',
  ':',
  '<',
  '>',
  '=',
  '|',
];

final RegExp _number = RegExp(r'(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?');
final RegExp _name = RegExp('[A-Za-z_][A-Za-z0-9_]*');

/// Splits [source] into tokens, with an [MathTokenKind.end] at the end.
///
/// Throws a [FormatException] at the first character that has no meaning in a
/// formula.
List<MathToken> tokenize(String source) {
  final tokens = <MathToken>[];
  void add(MathTokenKind kind, String text, int offset, [double value = 0]) =>
      tokens.add(MathToken(kind, text, offset, value));

  var i = 0;
  while (i < source.length) {
    final char = source[i];
    if (char.trim().isEmpty) {
      i++;
      continue;
    }
    final number = _number.matchAsPrefix(source, i);
    if (number != null) {
      final text = number[0]!;
      add(MathTokenKind.number, text, i, double.parse(text));
      i = number.end;
      continue;
    }
    final name = _name.matchAsPrefix(source, i);
    if (name != null) {
      add(MathTokenKind.name, name[0]!, i);
      i = name.end;
      continue;
    }
    final spelledName = _spelledNames[char];
    if (spelledName != null) {
      add(MathTokenKind.name, spelledName, i);
      i++;
      continue;
    }
    if (char == '⁻' || _superscripts.contains(char)) {
      i = _readSuperscript(source, i, add);
      continue;
    }
    final symbol =
        _spelledSymbols[char] ??
        _symbols.where((s) => source.startsWith(s, i)).firstOrNull;
    if (symbol == null) {
      throw FormatException('"$char" has no meaning in a formula', source, i);
    }
    add(MathTokenKind.symbol, symbol == '**' ? '^' : symbol, i);
    i += _spelledSymbols.containsKey(char) ? 1 : symbol.length;
  }
  add(MathTokenKind.end, '', source.length);
  return tokens;
}

/// Reads `²` as `^2` and `⁻¹` as `^-1`. Returns where the text goes on.
int _readSuperscript(
  String source,
  int start,
  void Function(MathTokenKind kind, String text, int offset, [double value])
  add,
) {
  add(MathTokenKind.symbol, '^', start);
  var i = start;
  if (source[i] == '⁻') {
    add(MathTokenKind.symbol, '-', i);
    i++;
  }
  final digits = StringBuffer();
  while (i < source.length && _superscripts.contains(source[i])) {
    digits.write(_superscripts.indexOf(source[i]));
    i++;
  }
  if (digits.isEmpty) {
    throw FormatException('A number is missing after "⁻"', source, start);
  }
  add(MathTokenKind.number, '$digits', start, double.parse('$digits'));
  return i;
}
