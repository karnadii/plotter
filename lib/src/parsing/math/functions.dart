import 'dart:math' as math;

/// A built-in function of the formula language.
final class MathFunction {
  const MathFunction._(
    this.name,
    this.evaluate, {
    this.minArguments = 1,
    this.maxArguments = 1,
    this.inverse,
    this.isPrefix = false,
    this.derivative,
  });

  /// The name it goes by.
  final String name;

  /// Computes the value. An undefined value is `double.nan`; this never throws.
  final double Function(List<double> arguments) evaluate;

  /// The fewest arguments it takes.
  final int minArguments;

  /// The most arguments it takes, or null for any number.
  final int? maxArguments;

  /// Name of the function that `sin^-1` stands for.
  final String? inverse;

  /// Whether it also works without parentheses, like `sin 2x`.
  final bool isPrefix;

  /// The derivative by its only argument, as a formula of `u`.
  final String? derivative;
}

double _pair(List<double> a, double Function(double x, double y) f) =>
    f(a[0], a[1]);

/// `sin`, `cos` and `tan` are exactly 0 at the multiples of pi that a double
/// can only come close to, so that `1/sin(x)` has a pole there.
bool _isMultipleOfPi(double v) => (v / math.pi).abs() % 1 == 0;

double _sin(double v) => _isMultipleOfPi(v) ? 0 : math.sin(v);
double _cos(double v) => _isMultipleOfPi(v - math.pi / 2) ? 0 : math.cos(v);
double _tan(double v) => _isMultipleOfPi(v)
    ? 0
    : _isMultipleOfPi(v - math.pi / 2)
    ? double.nan
    : math.tan(v);

double _sinh(double v) => v.abs() < 1e-5
    ? v
    : v.abs() > 709
    ? v.sign * math.exp(v.abs() - math.ln2)
    : (math.exp(v) - math.exp(-v)) / 2;
double _cosh(double v) => v.abs() > 709
    ? math.exp(v.abs() - math.ln2)
    : (math.exp(v) + math.exp(-v)) / 2;
double _tanh(double v) => v.abs() > 20 ? v.sign : _sinh(v) / _cosh(v);
double _asinh(double v) {
  final a = v.abs();
  if (a < 1e-5) return v;
  // The square overflows long before the logarithm does.
  if (a > 1e100) return v.sign * (math.log(a) + math.ln2);
  return v.sign * math.log(a + math.sqrt(a * a + 1));
}

double _acosh(double v) => v > 1e100
    ? math.log(v) + math.ln2
    : math.log(v + math.sqrt(v - 1) * math.sqrt(v + 1));
double _atanh(double v) => math.log((1 + v) / (1 - v)) / 2;

double _sign(double v) => v == 0 ? 0 : v.sign;

double _round(List<double> a) {
  final v = a[0];
  if (!v.isFinite) return v;
  if (a.length == 1) return v.roundToDouble();
  final unit = math.pow(10, a[1].roundToDouble()).toDouble();
  final rounded = (v * unit).roundToDouble() / unit;
  return rounded.isFinite ? rounded : v;
}

/// Root of any degree. An odd one also takes negative numbers.
double _root(double degree, double v) {
  if (v < 0 && isOddInteger(degree)) {
    return -math.pow(-v, 1 / degree).toDouble();
  }
  return math.pow(v, 1 / degree).toDouble();
}

/// Whether [v] is a whole number that 2 does not divide.
bool isOddInteger(double v) =>
    v.isFinite && v == v.roundToDouble() && v.abs() % 2 == 1;

double _cbrt(double v) {
  final root = _root(3, v);
  // Whole cubes have whole roots.
  final whole = root.roundToDouble();
  return whole * whole * whole == v ? whole : root;
}

double _log10(double v) {
  final log = math.log(v) / math.ln10;
  final whole = log.roundToDouble();
  return (log - whole).abs() < 1e-14 * math.max(1, whole.abs()) ? whole : log;
}

double _log2(double v) {
  final log = math.log(v) / math.ln2;
  final whole = log.roundToDouble();
  return (log - whole).abs() < 1e-14 * math.max(1, whole.abs()) ? whole : log;
}

const List<double> _lanczos = [
  676.5203681218851,
  -1259.1392167224028,
  771.32342877765313,
  -176.61502916214059,
  12.507343278686905,
  -0.13857109526572012,
  9.9843695780195716e-6,
  1.5056327351493116e-7,
];

/// The gamma function, `(v - 1)!` for whole numbers.
double gamma(double v) {
  if (v.isNaN || v == double.negativeInfinity) return double.nan;
  if (v == v.roundToDouble()) {
    if (v <= 0) return double.nan;
    if (v > 171) return double.infinity;
    var product = 1.0;
    for (var i = 2; i < v; i++) {
      product *= i;
    }
    return product;
  }
  if (v < 0.5) return math.pi / (math.sin(math.pi * v) * gamma(1 - v));
  if (v > 171.7) return double.infinity;
  final z = v - 1;
  var sum = 0.99999999999980993;
  for (final (i, c) in _lanczos.indexed) {
    sum += c / (z + i + 1);
  }
  final t = z + 7.5;
  // Taken in two halves, because the power overflows before the result does.
  final half = math.pow(t, (z + 0.5) / 2).toDouble();
  return math.sqrt(2 * math.pi) * half * math.exp(-t) * half * sum;
}

double _erf(double v) {
  if (v.isNaN) return v;
  final a = v.abs();
  if (a > 6) return v.sign;
  if (a < 2.5) {
    var term = a;
    var sum = a;
    for (var n = 1; n < 100 && term.abs() > 1e-17 * sum.abs(); n++) {
      term *= -a * a / n;
      sum += term / (2 * n + 1);
    }
    return v.sign * 2 / math.sqrt(math.pi) * sum;
  }
  // The continued fraction of the complement converges quickly out here.
  var fraction = 0.0;
  for (var n = 60; n > 0; n--) {
    fraction = n / 2 / (a + fraction);
  }
  final complement = math.exp(-a * a) / math.sqrt(math.pi) / (a + fraction);
  return v.sign * (1 - complement);
}

double _gcd(double a, double b) {
  var x = a.abs();
  var y = b.abs();
  if (!x.isFinite || !y.isFinite || x % 1 != 0 || y % 1 != 0) {
    return double.nan;
  }
  while (y != 0) {
    (x, y) = (y, x % y);
  }
  return x;
}

double _lcm(double a, double b) {
  final gcd = _gcd(a, b);
  if (gcd.isNaN) return gcd;
  return gcd == 0 ? 0 : (a / gcd * b).abs();
}

double _fold(List<double> a, double Function(double x, double y) f) =>
    a.reduce(f);

/// Ways to choose or, with [ordered], to line up [k] of [n] things.
double _choose(double n, double k, {required bool ordered}) {
  if (n % 1 != 0 || k % 1 != 0 || n < 0 || !n.isFinite || !k.isFinite) {
    return double.nan;
  }
  if (k < 0 || k > n) return 0;
  final steps = ordered ? k : math.min(k, n - k);
  var result = 1.0;
  for (var i = 0; i < steps && result.isFinite; i++) {
    result *= n - i;
    if (!ordered) result /= i + 1;
  }
  return ordered ? result : result.roundToDouble();
}

MathFunction _unary(
  String name,
  double Function(double v) f, {
  String? inverse,
  bool isPrefix = false,
  String? derivative,
}) => MathFunction._(
  name,
  (a) => f(a[0]),
  inverse: inverse,
  isPrefix: isPrefix,
  derivative: derivative,
);

final List<MathFunction> _all = [
  _unary('sin', _sin, inverse: 'asin', isPrefix: true, derivative: 'cos(u)'),
  _unary('cos', _cos, inverse: 'acos', isPrefix: true, derivative: '-sin(u)'),
  _unary(
    'tan',
    _tan,
    inverse: 'atan',
    isPrefix: true,
    derivative: '1/cos(u)^2',
  ),
  _unary(
    'sec',
    (v) => 1 / _cos(v),
    inverse: 'asec',
    isPrefix: true,
    derivative: 'sec(u)*tan(u)',
  ),
  _unary(
    'csc',
    (v) => 1 / _sin(v),
    inverse: 'acsc',
    isPrefix: true,
    derivative: '-csc(u)*cot(u)',
  ),
  _unary(
    'cot',
    (v) => _cos(v) / _sin(v),
    inverse: 'acot',
    isPrefix: true,
    derivative: '-1/sin(u)^2',
  ),
  _unary(
    'asin',
    math.asin,
    inverse: 'sin',
    isPrefix: true,
    derivative: '1/sqrt(1-u^2)',
  ),
  _unary(
    'acos',
    math.acos,
    inverse: 'cos',
    isPrefix: true,
    derivative: '-1/sqrt(1-u^2)',
  ),
  _unary(
    'atan',
    math.atan,
    inverse: 'tan',
    isPrefix: true,
    derivative: '1/(1+u^2)',
  ),
  _unary('asec', (v) => math.acos(1 / v), inverse: 'sec', isPrefix: true),
  _unary('acsc', (v) => math.asin(1 / v), inverse: 'csc', isPrefix: true),
  _unary(
    'acot',
    // Between 0 and pi, without a jump at 0.
    (v) => math.pi / 2 - math.atan(v),
    inverse: 'cot',
    isPrefix: true,
    derivative: '-1/(1+u^2)',
  ),
  MathFunction._(
    'atan2',
    (a) => _pair(a, math.atan2),
    minArguments: 2,
    maxArguments: 2,
  ),
  _unary(
    'sinh',
    _sinh,
    inverse: 'asinh',
    isPrefix: true,
    derivative: 'cosh(u)',
  ),
  _unary(
    'cosh',
    _cosh,
    inverse: 'acosh',
    isPrefix: true,
    derivative: 'sinh(u)',
  ),
  _unary(
    'tanh',
    _tanh,
    inverse: 'atanh',
    isPrefix: true,
    derivative: '1-tanh(u)^2',
  ),
  _unary(
    'sech',
    (v) => 1 / _cosh(v),
    inverse: 'asech',
    isPrefix: true,
    derivative: '-sech(u)*tanh(u)',
  ),
  _unary(
    'csch',
    (v) => 1 / _sinh(v),
    inverse: 'acsch',
    isPrefix: true,
    derivative: '-csch(u)*coth(u)',
  ),
  _unary(
    'coth',
    (v) => 1 / _tanh(v),
    inverse: 'acoth',
    isPrefix: true,
    derivative: '-csch(u)^2',
  ),
  _unary(
    'asinh',
    _asinh,
    inverse: 'sinh',
    isPrefix: true,
    derivative: '1/sqrt(u^2+1)',
  ),
  _unary(
    'acosh',
    _acosh,
    inverse: 'cosh',
    isPrefix: true,
    derivative: '1/(sqrt(u-1)*sqrt(u+1))',
  ),
  _unary(
    'atanh',
    _atanh,
    inverse: 'tanh',
    isPrefix: true,
    derivative: '1/(1-u^2)',
  ),
  _unary('asech', (v) => _acosh(1 / v), inverse: 'sech', isPrefix: true),
  _unary('acsch', (v) => _asinh(1 / v), inverse: 'csch', isPrefix: true),
  _unary('acoth', (v) => _atanh(1 / v), inverse: 'coth', isPrefix: true),
  _unary('exp', math.exp, inverse: 'ln', isPrefix: true, derivative: 'exp(u)'),
  _unary('ln', math.log, inverse: 'exp', isPrefix: true, derivative: '1/u'),
  MathFunction._(
    'log',
    // `log(x)` is the natural logarithm, and `log(base, x)` names its base.
    (a) => a.length == 1 ? math.log(a[0]) : math.log(a[1]) / math.log(a[0]),
    maxArguments: 2,
    isPrefix: true,
    derivative: '1/u',
  ),
  _unary('log2', _log2, isPrefix: true, derivative: '1/(u*ln(2))'),
  _unary('log10', _log10, isPrefix: true, derivative: '1/(u*ln(10))'),
  _unary('sqrt', math.sqrt, isPrefix: true, derivative: '1/(2*sqrt(u))'),
  _unary('cbrt', _cbrt, derivative: '1/(3*cbrt(u)^2)'),
  MathFunction._(
    'nrt',
    (a) => _pair(a, _root),
    minArguments: 2,
    maxArguments: 2,
  ),
  _unary('abs', (v) => v.abs(), derivative: 'u/abs(u)'),
  _unary('sign', _sign, derivative: '0*u'),
  _unary('floor', (v) => v.floorToDouble(), derivative: '0*u'),
  _unary('ceil', (v) => v.ceilToDouble(), derivative: '0*u'),
  _unary('trunc', (v) => v.truncateToDouble(), derivative: '0*u'),
  _unary('frac', (v) => v - v.truncateToDouble(), derivative: '1+0*u'),
  MathFunction._('round', _round, maxArguments: 2),
  MathFunction._(
    'mod',
    (a) => _pair(a, (x, y) => x % y),
    minArguments: 2,
    maxArguments: 2,
  ),
  MathFunction._('min', (a) => _fold(a, math.min), maxArguments: null),
  MathFunction._('max', (a) => _fold(a, math.max), maxArguments: null),
  MathFunction._(
    'clamp',
    (a) => math.min(math.max(a[0], a[1]), a[2]),
    minArguments: 3,
    maxArguments: 3,
  ),
  MathFunction._(
    'hypot',
    (a) => math.sqrt(a.fold(0, (sum, v) => sum + v * v)),
    minArguments: 2,
    maxArguments: null,
  ),
  MathFunction._(
    'gcd',
    (a) => _fold(a, _gcd),
    minArguments: 2,
    maxArguments: null,
  ),
  MathFunction._(
    'lcm',
    (a) => _fold(a, _lcm),
    minArguments: 2,
    maxArguments: null,
  ),
  _unary('gamma', gamma),
  _unary('factorial', (v) => gamma(v + 1)),
  _unary('erf', _erf, derivative: '2/sqrt(pi)*exp(-u^2)'),
  MathFunction._(
    'nCr',
    (a) => _pair(a, (n, k) => _choose(n, k, ordered: false)),
    minArguments: 2,
    maxArguments: 2,
  ),
  MathFunction._(
    'nPr',
    (a) => _pair(a, (n, k) => _choose(n, k, ordered: true)),
    minArguments: 2,
    maxArguments: 2,
  ),
];

const Map<String, String> _otherNames = {
  'arcsin': 'asin',
  'arccos': 'acos',
  'arctan': 'atan',
  'arcsinh': 'asinh',
  'arccosh': 'acosh',
  'arctanh': 'atanh',
  'arsinh': 'asinh',
  'arcosh': 'acosh',
  'artanh': 'atanh',
  'sgn': 'sign',
  'ceiling': 'ceil',
  'root': 'nrt',
  'nthroot': 'nrt',
  'fact': 'factorial',
  'cosec': 'csc',
};

final Map<String, MathFunction> _byName = {
  for (final f in _all) f.name: f,
  for (final MapEntry(key: name, value: target) in _otherNames.entries)
    name: _all.firstWhere((f) => f.name == target),
};

/// Every built-in function, by each of its names.
Map<String, MathFunction> get mathFunctions => _byName;

/// The built-in function called [name], also when it is capitalized.
MathFunction? mathFunction(String name) =>
    _byName[name] ?? _byName[name.toLowerCase()];
