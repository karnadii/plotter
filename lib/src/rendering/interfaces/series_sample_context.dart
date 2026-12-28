import '../../parsing/expression_parser.dart';
import '../../parsing/safe_evaluation.dart';
import '../plot_render_context.dart';
import '../../series/plot_parameters.dart';

/// Everything a host renderer needs to turn its own series into a sampled form
/// (see `SeriesRenderer.sample`).
///
/// Hosts use it to evaluate expressions against the live parameters, read the
/// visible window and canvas size, and decide how much work to do while the
/// plot is moving.
final class SeriesSampleContext {
  /// Creates a context; the sampler builds one per host series per frame.
  const SeriesSampleContext({
    required this.render,
    required this.parameters,
    required this.parser,
    required this.interactive,
  });

  /// World/screen mapping for this frame: the viewport window, the canvas size
  /// and the resolved config (including the log/linear scale).
  final PlotRenderContext render;

  /// The parameter values (sliders, dragged points) for this frame.
  final PlotParameters parameters;

  /// The expression parser behind the plot's sampler.
  final ExpressionParser parser;

  /// True while the plot is being panned, zoomed or animated. A cheaper,
  /// coarser sample is fine now; the settled frame that follows asks again with
  /// `false`.
  final bool interactive;

  /// Evaluates [expression] at [x] with this frame's [parameters]. `NaN` when
  /// it cannot be evaluated, like the built-in series.
  double evaluate(String expression, double x) =>
      parser.valueAt(expression, x, parameters.values);
}
