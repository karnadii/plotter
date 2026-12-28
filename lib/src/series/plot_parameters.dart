import 'package:equatable/equatable.dart';

/// A bundle of named numeric parameters passed to a parser during sampling.
///
/// `PlotParameters` is the value type carried by the plot for animation
/// (sliders, drags, scripted tween). Its `Equatable` deep value-equality
/// is load-bearing: `PlotPainter.shouldRepaint` and the curve cache's
/// `_CacheKey.props[]` compare parameter bundles for change.
///
/// Instances are immutable after construction: never mutate a map after
/// handing it to a bundle, because equality/hashCode depend on its contents.
/// Use [PlotParameters.from] when copying from a mutable map.
final class PlotParameters extends Equatable {
  /// `const` constructor. [values] defaults to `{}`; pass a
  /// map to pre-populate known parameters.
  const PlotParameters([this.values = const {}]);

  /// Creates a bundle from [values], copying and freezing the map so later mutations of
  /// the caller's map cannot change this (Equatable) value.
  factory PlotParameters.from(Map<String, double> values) =>
      PlotParameters(Map<String, double>.unmodifiable(values));

  /// The parameter map. Keys are engine-defined names (`a`, `k`, `t`,
  /// …); values are the numbers bound to each key.
  final Map<String, double> values;

  /// The empty parameter bundle; used as the initial state before
  /// any drag / animation has populated values.
  static const empty = PlotParameters();

  /// Look up a parameter by name. `null` when unset.
  double? operator [](String name) => values[name];

  /// True when no parameters are set (i.e. equal to [empty]).
  bool get isEmpty => values.isEmpty;

  /// True when at least one parameter is set.
  bool get isNotEmpty => values.isNotEmpty;

  /// Returns a new bundle with [name] set to [value]. Existing keys
  /// are preserved.
  PlotParameters withValue(String name, double value) =>
      PlotParameters.from({...values, name: value});

  /// Returns a new bundle with [updates] merged on top.
  PlotParameters withValues(Map<String, double> updates) =>
      PlotParameters.from({...values, ...updates});

  @override
  List<Object?> get props => [values];
}
