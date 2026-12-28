import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../series/plot_parameters.dart';

/// Binds an externally-owned [Animation] to a set of named parameters
/// and rebuilds the [builder] subtree on each tick with a fresh
/// [PlotParameters] payload.
///
/// `ParameterAnimation` is the thin binding layer between an
/// animation source (the host's [AnimationController], a
/// [CurvedAnimation], a [Tween]-wrapped animation, etc.) and the
/// [Plot] widget. Plotter does **not** own the controller, the
/// play/pause logic, the speed control, or the slider UI — those
/// are the host's responsibility (Flutter's `AnimationController`
/// already exposes `repeat(reverse: true)`, `stop()`, `duration`,
/// and `.value` for seek). This widget reads `animation.value`
/// and converts it into per-parameter numeric values for the
/// plot.
///
/// ## Usage
///
/// Pass a builder that takes the current [PlotParameters] and
/// returns the [Plot] (or any subtree that consumes parameters):
///
/// ```dart
/// class _Demo extends StatefulWidget {
///   @override
///   State<_Demo> createState() => _DemoState();
/// }
///
/// class _DemoState extends State<_Demo>
///     with SingleTickerProviderStateMixin {
///   late final AnimationController _controller;
///
///   @override
///   void initState() {
///     super.initState();
///     _controller = AnimationController(
///       vsync: this,
///       duration: const Duration(seconds: 6),
///     )..repeat();
///   }
///
///   @override
///   void dispose() {
///     _controller.dispose();
///     super.dispose();
///   }
///
///   @override
///   Widget build(BuildContext context) {
///     return ParameterAnimation(
///       animation: _controller,
///       parameters: const [
///         AnimatedParameter(name: 'a', min: 0, max: 10, reverse: true),
///         AnimatedParameter(
///           name: 'b',
///           min: 1,
///           max: 5,
///           reverse: true,
///           phaseOffset: 0.25,
///         ),
///       ],
///       builder: (params) => Plot(
///         spec: PlotSpec(
///           series: [
///             FunctionSeries(expression: 'sin(a * x) + cos(b * x)'),
///           ],
///         ),
///         parameters: params,
///       ),
///     );
///  }
/// }
/// ```
///
/// ## Phase offsets
///
/// Distinct [AnimatedParameter.phaseOffset] values per parameter
/// keep the resulting curve morphing — without offsets, every
/// parameter hits its midpoint at the same instant and the curve
/// freezes for a frame. `phaseOffset` is in `[0, 1)`; pass
/// `1/N` for `N` parameters that should each peak one `N`-th of
/// the cycle apart.
class ParameterAnimation extends StatefulWidget {
  /// The animation source. Any [Animation<double>] in `[0, 1]`
  /// works — typically the host's [AnimationController], possibly
  /// wrapped in a [CurvedAnimation] or a [Tween].
  final Animation<double> animation;

  /// Parameters to bind into the [builder] output. The animation
  /// value is scaled per-parameter to `[min, max]` with an
  /// optional [AnimatedParameter.phaseOffset].
  final List<AnimatedParameter> parameters;

  /// Builds the subtree for the current [PlotParameters]. Called
  /// once at mount with the initial values, then again on every
  /// animation tick where at least one parameter value changed.
  final Widget Function(PlotParameters parameters) builder;

  /// `const` constructor. All three arguments are required.
  const ParameterAnimation({
    super.key,
    required this.animation,
    required this.parameters,
    required this.builder,
  });

  @override
  State<ParameterAnimation> createState() => _ParameterAnimationState();
}

class _ParameterAnimationState extends State<ParameterAnimation> {
  late Map<String, double> _values;

  @override
  void initState() {
    super.initState();
    _values = _startValues();
    widget.animation.addListener(_onTick);
  }

  Map<String, double> _startValues() => {
    for (final p in widget.parameters)
      p.name: p.initial ?? p._at(widget.animation.value),
  };

  @override
  void didUpdateWidget(covariant ParameterAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation) {
      oldWidget.animation.removeListener(_onTick);
      widget.animation.addListener(_onTick);
      _syncFromAnimation();
    }
    if (!listEquals(widget.parameters, oldWidget.parameters)) {
      _values = _startValues();
    }
  }

  @override
  void dispose() {
    widget.animation.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    if (_syncFromAnimation()) setState(() {});
  }

  /// Reads the current animation value and updates `_values`
  /// in place. Returns `true` if any value changed (caller uses
  /// this to decide whether to call `setState`).
  bool _syncFromAnimation() {
    final t = widget.animation.value;
    var changed = false;
    for (final p in widget.parameters) {
      final next = p._at(t);
      if (_values[p.name] != next) {
        _values[p.name] = next;
        changed = true;
      }
    }
    return changed;
  }

  PlotParameters _buildParameters() {
    return PlotParameters(Map<String, double>.from(_values));
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(_buildParameters());
  }
}

/// A single named parameter exposed by [ParameterAnimation].
///
/// [name] is the identifier used inside series expressions
/// (e.g. `a` for `sin(a*x)`). [min] and [max] bound the value
/// range; the animation value `t ∈ [0, 1]` is mapped to
/// `min + (max - min) * ((t + phaseOffset) % 1.0)`. [initial] is
/// the value used before the first animation tick. [phaseOffset] in `[0, 1)`
/// staggers multiple parameters so the curve stays in motion.
///
/// At the end of a cycle the value starts at [min] again. That is right for an
/// angle that has gone all the way round. With [reverse] it goes back instead,
/// so nothing jumps.
final class AnimatedParameter extends Equatable {
  /// `const` constructor. Asserts: `min < max`, `phaseOffset ∈ [0, 1)`.
  const AnimatedParameter({
    required this.name,
    required this.min,
    required this.max,
    this.initial,
    this.phaseOffset = 0,
    this.reverse = false,
  }) : assert(min < max, 'min must be less than max'),
       assert(
         phaseOffset >= 0 && phaseOffset < 1,
         'phaseOffset must be in [0, 1)',
       );

  /// Identifier used in the series expression (e.g. `a` for
  /// `sin(a*x)`).
  final String name;

  /// Lower bound of the parameter range.
  final double min;

  /// Upper bound of the parameter range.
  final double max;

  /// The value before the first animation tick. Without one it is the value
  /// that belongs to where the animation is.
  final double? initial;

  /// Phase offset in `[0, 1)`. Distinct offsets per parameter
  /// keep the curve morphing. Without offsets, every parameter
  /// passes through its midpoint at the same instant.
  final double phaseOffset;

  /// Whether the value goes from [min] to [max] and back within one cycle.
  ///
  /// Let the animation itself run forward only, with `repeat()`. One that
  /// turns round as well would do so in the middle of a value that has a
  /// [phaseOffset].
  final bool reverse;

  @override
  List<Object?> get props => [name, min, max, initial, phaseOffset, reverse];

  double _at(double phase) {
    // The animation value `phase` is in `[0, 1]`. Standard modulo
    // `1.0 % 1.0 == 0` would wrap the sweep peak back to the start instead of
    // reaching `max`. Compute floor(`phase + phaseOffset`) and subtract so an
    // exact integer wrap maps to 1.0 (the upper bound).
    final raw = phase + phaseOffset;
    final integerPart = raw.floor().toDouble();
    var shifted = raw - integerPart;
    // Edge case: shifted == 0.0 means we landed exactly on an
    // integer, which the user intends as the peak. Map to 1.0.
    if (shifted == 0.0 && raw > 0.0) shifted = 1.0;
    if (reverse) shifted = 1 - (2 * shifted - 1).abs();
    return min + (max - min) * shifted;
  }
}
