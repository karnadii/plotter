// List comprehension and bracketed list expansion.
//
// Turns `[BODY for VAR=START..END]` (optionally with `STEP S`) into a list of
// plain expressions with `VAR` substituted by numeric literals, and turns a
// simple bracketed list `[1, 2, 3]` into its comma-separated members. The
// expander is a pure string pass: it never evaluates expressions and never
// throws — unrecognised or malformed input is returned as a single element.

/// Maximum number of elements a single comprehension may produce.
///
/// Guards against runaway ranges such as `[k for k=1..1e12]` so a malformed
/// expression cannot stall the parse/UI isolate.
const int kMaxListComprehensionElements = 1000;

/// Expands a list comprehension or a plain bracketed list.
///
/// Supported forms:
///
/// * `[BODY for VAR=START..END]` — `VAR` counts from `START` to `END` in
///   increments of `1`.
/// * `[BODY for VAR=START..END STEP S]` — `VAR` counts by `S` (which may be
///   negative for a descending range).
/// * `[A, B, C]` — a plain bracketed list; members are returned trimmed.
///
/// Numeric bounds and steps may be negative or decimal, `BODY` may contain
/// nested parentheses/brackets around the `for` keyword, and the variable is
/// substituted only as a whole identifier (so `k` does not replace the `k` in
/// `kk`). A number may stand directly before it, as in `2k`. A value goes in
/// brackets where the formula would mean something else without them: `k^2`
/// becomes `(-2)^2`. Integer-valued samples are rendered without a trailing
/// `.0`.
///
/// Fail-soft: returns `[expression]` unchanged when the syntax is not
/// recognised, bounds/steps are not finite, the step is zero, or the range
/// cannot be parsed. The function never throws. Output is capped at
/// [kMaxListComprehensionElements] entries.
List<String> expandListComprehension(String expression) {
  try {
    final source = expression.trim();
    if (source.isEmpty) return <String>[expression];
    if (!source.startsWith('[')) return <String>[expression];

    final close = _matchingClose(source, 0);
    if (close == null || close != source.length - 1) {
      return <String>[expression];
    }

    final inner = source.substring(1, close);
    final forIndex = _findTopLevelKeyword(inner, 'for');
    if (forIndex < 0) return _splitPlainList(inner);

    final body = inner.substring(0, forIndex).trim();
    final clause = inner.substring(forIndex + 3).trim();
    if (body.isEmpty) return <String>[expression];

    final parsed = _parseForClause(clause);
    if (parsed == null) return <String>[expression];

    final (:variable, :start, :end, :step) = parsed;
    final substitute = _wholeWordReplacer(variable);
    final values = <String>[];

    // Rounding must not lose the last value: 3 * 0.1 is a little more than 0.3.
    final lastIndex = (end - start) / step + 1e-9;
    for (var i = 0; i < kMaxListComprehensionElements && i <= lastIndex; i++) {
      final value = start + i * step;
      final isZero = value.abs() < start.abs() * 1e-12;
      values.add(substitute(body, isZero ? '0' : _formatNumber(value)));
    }

    return values;
  } catch (_) {
    return <String>[expression];
  }
}

/// Index of the matching closing bracket for the opener at [open], or null.
int? _matchingClose(String source, int open) {
  if (open >= source.length || source[open] != '[') return null;
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    final c = source[i];
    if (c == '[') depth++;
    if (c == ']') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return null;
}

/// Finds [keyword] at bracket/paren depth zero bounded by non-identifier chars.
///
/// When [caseInsensitive] is true the comparison ignores case (used for the
/// optional `STEP` keyword, which is accepted in any casing).
int _findTopLevelKeyword(
  String source,
  String keyword, {
  bool caseInsensitive = false,
}) {
  final expected = caseInsensitive ? keyword.toLowerCase() : keyword;
  var round = 0;
  var square = 0;
  var curly = 0;
  for (var i = 0; i <= source.length - keyword.length; i++) {
    final c = source[i];
    if (c == '(') round++;
    if (c == ')') round--;
    if (c == '[') square++;
    if (c == ']') square--;
    if (c == '{') curly++;
    if (c == '}') curly--;
    if (round != 0 || square != 0 || curly != 0) continue;
    if (i == 0 || !_isIdentifierPart(source[i - 1])) {
      final end = i + keyword.length;
      final candidate = caseInsensitive
          ? source.substring(i, end).toLowerCase()
          : source.substring(i, end);
      if (candidate == expected &&
          (end >= source.length || !_isIdentifierPart(source[end]))) {
        return i;
      }
    }
  }
  return -1;
}

/// Parses `VAR=START..END [STEP S]` into its components, or null when invalid.
({String variable, double start, double end, double step})? _parseForClause(
  String clause,
) {
  final eq = _indexOfTopLevel(clause, '=');
  if (eq < 0) return null;
  final variable = clause.substring(0, eq).trim();
  if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(variable)) return null;

  final range = clause.substring(eq + 1).trim();
  final dots = _indexOfTopLevel(range, '..');
  if (dots < 0) return null;

  final startText = range.substring(0, dots).trim();
  var rest = range.substring(dots + 2).trim();
  var step = 1.0;

  final stepIndex = _findTopLevelKeyword(rest, 'step', caseInsensitive: true);
  if (stepIndex >= 0) {
    final endText = rest.substring(0, stepIndex).trim();
    final stepText = rest.substring(stepIndex + 4).trim();
    final parsedEnd = double.tryParse(endText);
    final parsedStep = double.tryParse(stepText);
    final parsedStart = double.tryParse(startText);
    if (parsedStart == null ||
        parsedEnd == null ||
        parsedStep == null ||
        !parsedStart.isFinite ||
        !parsedEnd.isFinite ||
        !parsedStep.isFinite ||
        parsedStep == 0) {
      return null;
    }
    return (
      variable: variable,
      start: parsedStart,
      end: parsedEnd,
      step: parsedStep,
    );
  }

  final parsedStart = double.tryParse(startText);
  final parsedEnd = double.tryParse(rest);
  if (parsedStart == null ||
      parsedEnd == null ||
      !parsedStart.isFinite ||
      !parsedEnd.isFinite) {
    return null;
  }
  return (variable: variable, start: parsedStart, end: parsedEnd, step: step);
}

/// First index of [needle] at bracket/paren depth zero, or -1.
int _indexOfTopLevel(String source, String needle) {
  var round = 0;
  var square = 0;
  var curly = 0;
  for (var i = 0; i <= source.length - needle.length; i++) {
    final c = source[i];
    if (c == '(') round++;
    if (c == ')') round--;
    if (c == '[') square++;
    if (c == ']') square--;
    if (c == '{') curly++;
    if (c == '}') curly--;
    if (round != 0 || square != 0 || curly != 0) continue;
    if (source.startsWith(needle, i)) return i;
  }
  return -1;
}

/// Splits a plain bracketed list on top-level commas.
List<String> _splitPlainList(String inner) {
  final trimmed = inner.trim();
  if (trimmed.isEmpty) return const <String>[];
  final parts = <String>[];
  var depth = 0;
  var start = 0;
  for (var i = 0; i < trimmed.length; i++) {
    final c = trimmed[i];
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') depth--;
    if (c == ',' && depth == 0) {
      final part = trimmed.substring(start, i).trim();
      if (part.isNotEmpty) parts.add(part);
      start = i + 1;
    }
  }
  final last = trimmed.substring(start).trim();
  if (last.isNotEmpty) parts.add(last);
  return parts;
}

/// Builds a function that replaces whole-word occurrences of [word] in a body.
String Function(String body, String replacement) _wholeWordReplacer(
  String word,
) {
  final pattern = RegExp(
    '(?<![A-Za-z_][A-Za-z0-9_]*)${RegExp.escape(word)}(?![A-Za-z0-9_])',
  );
  final operandBefore = RegExp(r'[A-Za-z0-9_]\s*$');
  final operandAfter = RegExp(r'^\s+[A-Za-z0-9_]');
  return (body, replacement) {
    if (body == word) return replacement;
    return body.replaceAllMapped(pattern, (match) {
      final needsBrackets =
          replacement.startsWith('-') ||
          operandBefore.hasMatch(body.substring(0, match.start)) ||
          operandAfter.hasMatch(body.substring(match.end));
      return needsBrackets ? '($replacement)' : replacement;
    });
  };
}

/// Renders a numeric sample compactly (integers without a trailing `.0`).
String _formatNumber(double value) {
  if (!value.isFinite) return value.toString();
  var text = value.toStringAsFixed(10);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  if (text == '-0') text = '0';
  // Ten decimals are too few for a tiny value.
  final error = (double.parse(text) - value).abs();
  return error > value.abs() * 1e-9 ? '$value' : text;
}

/// True when [c] may appear in an identifier.
bool _isIdentifierPart(String c) {
  final code = c.codeUnitAt(0);
  return (code >= 65 && code <= 90) ||
      (code >= 97 && code <= 122) ||
      (code >= 48 && code <= 57) ||
      c == '_';
}
