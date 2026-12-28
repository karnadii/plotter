import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/sampling/kernels/field_trajectory_kernel.dart';
import 'package:plotter/src/core/math/function_sampler_kernel.dart';
import 'package:plotter/src/core/math/implicit_contour_grid_kernel.dart';
import 'package:plotter/src/core/math/parametric_polar_sampler_kernel.dart';
import 'package:plotter/src/core/math/scalar_solvers.dart';
import 'package:plotter/src/frame/curve_intersection_kernel.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Guards for the shared sampling kernels: directly callable, and
/// the synchronous / batch lanes delegate to the same math (no drift).
void main() {
  group('shared sampling kernels', () {
    test('function kernel sample-count policy is the lane policy', () {
      for (final range in [0.1, 1.0, 50.0, 250.0]) {
        for (final parameterSpace in [false, true]) {
          expect(
            calculateSteps(range, 400, parameterSpace: parameterSpace),
            CurveSampling.calculateSteps(
              range,
              400,
              parameterSpace: parameterSpace,
            ),
            reason: 'range=$range parameterSpace=$parameterSpace',
          );
        }
      }
    });

    test('clip resolution: sync and async kernel variants agree', () async {
      final parser = MathParser();
      const params = <String, double>{'a': 2.0};
      List<double> syncEval(String e, List<double> xs) =>
          parser.evaluateMany(e, xs, params);
      Future<List<double>> asyncEval(String e, List<double> xs) async =>
          syncEval(e, xs);

      // Expression-valued bound (a regression case).
      expect(resolveClipBoundSync(syncEval, 'a', double.negativeInfinity), 2.0);
      expect(
        await resolveClipBoundAsync(asyncEval, 'a', double.negativeInfinity),
        2.0,
      );
      // Numeric literal short-circuits without an evaluator round-trip.
      expect(resolveClipBoundSync(syncEval, '3.5', 0), 3.5);
      expect(await resolveClipBoundAsync(asyncEval, '3.5', 0), 3.5);
      // A throwing evaluator fails soft to the caller's fallback.
      List<double> throwingEval(String e, List<double> xs) =>
          throw const FormatException('bad expression');
      Future<List<double>> throwingAsync(String e, List<double> xs) async =>
          throwingEval(e, xs);
      expect(resolveClipBoundSync(throwingEval, 'bad(', 7), 7);
      expect(await resolveClipBoundAsync(throwingAsync, 'bad(', 7), 7);
      // Null bound keeps the fallback.
      expect(resolveClipBoundSync(syncEval, null, 9), 9);
      expect(await resolveClipBoundAsync(asyncEval, null, 9), 9);
    });

    test('POI kernel helpers match the CurveSampling delegator', () {
      final a = SampledCurve([
        const SampledPoint(x: 0, y: -1, valid: true),
        const SampledPoint(x: 1, y: 1, valid: true),
      ], const []);
      final b = SampledCurve([
        const SampledPoint(x: 0, y: 1, valid: true),
        const SampledPoint(x: 1, y: -1, valid: true),
      ], const []);
      final fromKernel = sampleIntersections(a, b, xMin: 0, xMax: 1);
      final fromLane = CurveSampling.sampleIntersections(
        a,
        b,
        xMin: 0,
        xMax: 1,
      );
      expect(fromKernel, hasLength(1));
      expect(fromLane.length, fromKernel.length);
      expect(fromLane.single.x, closeTo(fromKernel.single.x, 1e-12));

      final vertex = parabolicVertex(-1, 1, 0, 0, 1, 1);
      expect(vertex.x, closeTo(0, 1e-12));
      expect(vertex.y, closeTo(0, 1e-12));
    });

    test('parametric/polar grid kernel helpers are shared math', () {
      expect(linspace(0, 1, 4), [0, 0.25, 0.5, 0.75, 1]);
      final grid = interactiveParametricGrid(0, 2 * math.pi, 10);
      expect(grid.first, 0);
      expect(grid.last, closeTo(2 * math.pi, 1e-9));
      expect(
        polarSampleCount(
          thetaMin: 0,
          thetaMax: 2 * math.pi,
          canvasWidth: 400,
          sampleCount: null,
        ),
        calculateSteps(2 * math.pi, 400, parameterSpace: true),
      );
      expect(
        polarSampleCount(
          thetaMin: 0,
          thetaMax: 2 * math.pi,
          canvasWidth: 400,
          sampleCount: 0,
        ),
        1,
      );
    });

    test('grid and field kernel helpers are directly callable', () {
      final geometry = implicitGridGeometry(
        x: const AxisSpan(-5, 5),
        y: const AxisSpan(-5, 5),
        canvasWidth: 400,
        canvasHeight: 400,
        gridResolutionOverride: 20,
      );
      expect(geometry.gridXCount, 20);
      expect(geometry.gridYCount, 20);
      expect(geometry.x.min, lessThan(-5));
      expect(geometry.x.max, greaterThan(5));

      final vectors = assembleVectorSamples(
        const [0, 1],
        0,
        const [3, double.nan],
        const [4, 4],
      );
      expect(vectors, hasLength(1));
      expect(magnitudeRange(vectors).max, closeTo(5, 1e-12));

      final trajectory = stitchTrajectory(
        forward: const [
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: 1, y: 1, valid: true),
        ],
        // Backward leg is seed-first (seed, then decreasing x).
        backward: const [
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: -1, y: -1, valid: true),
        ],
        logX: false,
        logY: false,
      );
      expect(trajectory.points, hasLength(3));
      expect(trajectory.points.first.x, -1);
      expect(trajectory.points.last.x, 1);
    });
  });
}
