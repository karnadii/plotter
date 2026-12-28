import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;

/// Solver numerics batch guards.
///
/// The slope integrator scales its error relatively, so the same
/// ODE at two magnitudes takes a comparable number of steps (absolute-
/// only control refines the large-scale twin far more).
/// `derivativeAt` requires adjacent same-segment samples — slopes
/// spanning a segment break or an invalid gap return null instead of
/// a secant across the discontinuity.
Future<List<SampledPoint>> _trajectory(double y0) async {
  final frame = await SyncExpressionSampler().sample(
    PlotSampleRequest(
      spec: PlotSpec(
        series: [
          SlopeFieldSeries(
            expression: 'y / 10 + 1',
            resolution: 6,
            stepCount: 10,
            initialConditions: [Offset(0, y0)],
          ),
        ],
      ),
      config: ResolvedConfig(
        viewport: const vp.ViewportSpec(
          xMin: 0,
          xMax: 10,
          yMin: -1e7,
          yMax: 1e7,
          lockAspectRatio: false,
        ),
      ),
      panZoom: const PanZoom(),
      size: const Size(400, 400),
      revision: 0,
    ),
  );
  final slope = frame.series.first as SampledSlopeFieldSeries;
  return slope.trajectories.first.points;
}

void main() {
  group('integrator relative error', () {
    test('same ODE at two scales takes comparable steps', () async {
      final small = await _trajectory(0);
      final big = await _trajectory(1e6);
      for (final pts in [small, big]) {
        expect(pts, isNotEmpty);
        expect(pts.every((p) => p.x.isFinite && p.y.isFinite), isTrue);
        // No reject-budget truncation: both runs reach the edge.
        expect(pts.last.x, closeTo(10.0, 1e-9));
      }
      // Absolute-only control refines the large-scale twin ~2.8× more;
      // relative control keeps the ratio near 1 either way.
      final ratio = big.length / small.length;
      expect(
        ratio,
        lessThan(2.0),
        reason: 'step counts must be scale-invariant (got $ratio)',
      );
    });
  });

  group('derivativeAt adjacency', () {
    test('null across a segment break', () {
      // Consecutive valid samples from different segments (pole break
      // between x=1 and x=2): the secant is meaningless.
      final curve = SampledCurve(
        const [
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: 1, y: 100, valid: true),
          SampledPoint(x: 2, y: 101, valid: true),
          SampledPoint(x: 3, y: 102, valid: true),
        ],
        const [0, 2],
      );
      expect(curve.derivativeAt(1.5), isNull);
    });

    test('null across an invalid gap', () {
      final curve = SampledCurve(
        const [
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: 1, y: 2, valid: true),
          SampledPoint.invalid,
          SampledPoint(x: 3, y: 6, valid: true),
          SampledPoint(x: 4, y: 8, valid: true),
        ],
        const [0],
      );
      expect(curve.derivativeAt(2), isNull);
    });

    test('interior adjacent pair still differentiates', () {
      final curve = SampledCurve(
        const [
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: 1, y: 1, valid: true),
          SampledPoint(x: 2, y: 4, valid: true),
        ],
        const [0],
      );
      final slope = curve.derivativeAt(1.5);
      expect(slope, isNotNull);
      final (:dx, :dy) = slope!;
      expect(dy / dx, closeTo(3.0, 1e-9));
    });
  });
}
