import 'math/scalar_solvers.dart' as poi;
import 'math/riemann_kernel.dart' as riemann;
import 'math/sample_math.dart' as sample_math;

/// Curated facade over plotter's calculator-grade numerical kernels.
///
/// These are the algorithms hosts most often want to reuse when writing their
/// own sampler or renderer. They delegate to the same internal kernels the
/// built-in engine uses, so results are bit-for-bit identical. Internal kernels
/// are deliberately not exported individually — that keeps the engine free to
/// change its implementation without breaking host code.
abstract final class PlotMath {
  /// Snaps [value] to the nearest multiple of [step].
  ///
  /// Returns [value] unchanged when [step] is not finite and positive, when
  /// [value] is not finite, or when either magnitude is large enough that the
  /// intermediate quotient could overflow a 64-bit integer in `round()`.
  /// This is the single canonical quantization used by crosshair grid snap,
  /// draggable-point grid capture and cache-key bucketing.
  static double quantizeToStep(double value, double step) {
    if (!value.isFinite || !step.isFinite || step <= 0) return value;
    if (value.abs() >= 1e15) return value;
    final quotient = value / step;
    if (!quotient.isFinite || quotient.abs() >= 1e15) return value;
    return quotient.round() * step;
  }

  /// Refines a bracketed root of [f] with Brent's method (`1e-12` default).
  ///
  /// [a] and [b] must bracket a sign change. Degenerate brackets return the
  /// midpoint fail-soft.
  static double brentRoot(
    double Function(double x) f,
    double a,
    double b, {
    double tolerance = 1e-12,
    int maxIterations = 60,
  }) => poi.brentRoot(
    f,
    a,
    b,
    tolerance: tolerance,
    maxIterations: maxIterations,
  );

  /// Locates a local extremum of [f] in `[a, b]` with golden-section search
  /// (`1e-10` default). Returns `(x: ..., y: ...)`; pass [maximize] for a maximum.
  static ({double x, double y}) goldenSectionExtremum(
    double Function(double x) f,
    double a,
    double b, {
    double tolerance = 1e-10,
    int maxIterations = 100,
    bool maximize = false,
  }) => poi.goldenSectionExtremum(
    f,
    a,
    b,
    tolerance: tolerance,
    maxIterations: maxIterations,
    maximize: maximize,
  );

  /// Vertex `(x:, y:)` of the parabola through three samples, solved in
  /// middle-shifted coordinates for numerical hygiene.
  static ({double x, double y}) parabolicVertex(
    double x0,
    double y0,
    double x1,
    double y1,
    double x2,
    double y2,
  ) => poi.parabolicVertex(x0, y0, x1, y1, x2, y2);

  /// Perpendicular distance from canvas point `(px, py)` to segment
  /// `(ax, ay) → (bx, by)`.
  static double chordDeviation(
    double ax,
    double ay,
    double bx,
    double by,
    double px,
    double py,
  ) => sample_math.chordDeviation(ax, ay, bx, by, px, py);

  /// Whether a screen-space segment needs a midpoint for smooth refinement.
  static bool segmentNeedsRefinement({
    required double ax,
    required double ay,
    required double bx,
    required double by,
    required double mx,
    required double my,
    required double width,
    required double height,
    double margin = 32,
    double threshold = 0.75,
  }) => sample_math.segmentNeedsRefinement(
    ax: ax,
    ay: ay,
    bx: bx,
    by: by,
    mx: mx,
    my: my,
    width: width,
    height: height,
    margin: margin,
    threshold: threshold,
  );

  /// Builds Riemann rectangles approximating the integral of [f] over `[a, b]`
  /// with [partitionCount] subintervals using [method].
  static List<riemann.RiemannRectangle> riemannRectangles(
    double Function(double) f,
    double a,
    double b,
    int partitionCount,
    riemann.RiemannMethod method,
  ) => riemann.buildRiemannRectangles(f, a, b, partitionCount, method);

  /// Approximates the integral of [f] over `[a, b]` with [partitionCount]
  /// subintervals using [method].
  static double riemannSum(
    double Function(double) f,
    double a,
    double b,
    int partitionCount,
    riemann.RiemannMethod method,
  ) => riemann.riemannSum(f, a, b, partitionCount, method);
}
