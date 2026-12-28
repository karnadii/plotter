// Minor lines of logarithmic axes. Part of the `grid_renderer.dart` library.
part of 'grid_renderer.dart';

/// The 2, 3, ... 9 multiples of every power of ten inside [range].
///
/// Yields nothing when the tightest pair, 9 and 10, would be closer than
/// [_minPixelGap].
Iterable<double> _decadeLines(ViewportRange range, double pixelLength) sync* {
  if (range.min <= 0 || range.max <= range.min || !range.max.isFinite) return;
  final lo = Transforms.log10(range.min);
  final hi = Transforms.log10(range.max);
  final tightest = 1 - Transforms.log10(9);
  if (pixelLength / (hi - lo) * tightest < _minPixelGap) return;
  for (var decade = lo.floor(); decade <= hi.floor(); decade++) {
    final base = Transforms.pow10(decade.toDouble());
    for (var m = 2; m <= 9; m++) {
      final value = m * base;
      if (value >= range.min && value <= range.max) yield value;
    }
  }
}
