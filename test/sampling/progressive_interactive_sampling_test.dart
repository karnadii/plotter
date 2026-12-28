import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/math/implicit_contour_grid_kernel.dart';

/// `PlotSamplingPhase.interactive` is a progressive frame: it uses a coarser
/// base grid (and skips parametric/polar refinement) while parameters change,
/// then a `settled` frame restores full quality when motion stops. These
/// tests pin that contract and the cache separation between the two phases.
void main() {
  const size = ui.Size(640, 480);
  final config = ResolvedConfig(theme: PlotTheme.light());

  PlotFrame sample(
    List<PlotSeries> series, {
    required PlotSamplingPhase phase,
    Map<String, double> parameters = const {},
    int revision = 1,
  }) {
    // The default sampler completes synchronously; draining the Future keeps
    // the helper usable with `await` without a real async dispatch.
    final future = SyncExpressionSampler(parser: MathParser()).sample(
      PlotSampleRequest(
        spec: PlotSpec(series: series),
        config: config,
        panZoom: const PanZoom(),
        size: size,
        revision: revision,
        parameters: PlotParameters(parameters),
        phase: phase,
      ),
    );
    late PlotFrame frame;
    future.then((f) => frame = f);
    return frame;
  }

  int pointCount(PlotFrame frame) => frame.series
      .whereType<SampledCurveSeries>()
      .expand((s) => s.curve.points)
      .length;

  group('progressive interactive sampling', () {
    test('parametric interactive grid is coarser than the settled frame', () {
      final series = [
        ParametricSeries(
          xExpression: 'cos(3*t)',
          yExpression: 'sin(4*t)',
          tMin: '0',
          tMax: '4 * pi',
        ),
      ];
      final interactive = pointCount(
        sample(series, phase: PlotSamplingPhase.interactive),
      );
      final settled = pointCount(
        sample(series, phase: PlotSamplingPhase.settled),
      );
      expect(interactive, lessThan(settled));
      expect(settled, 2401);
    });

    test('interactive and settled curves never share a cache entry', () async {
      // Reuse one sampler so a stale hit would be observable: the settled
      // frame must still be full-resolution even after an interactive pass.
      final sampler = SyncExpressionSampler(parser: MathParser());
      final series = [
        ParametricSeries(
          xExpression: 'cos(t)',
          yExpression: 'sin(t)',
          tMin: '0',
          tMax: '4 * pi',
        ),
      ];
      Future<int> count(PlotSamplingPhase phase) async {
        final frame = await sampler.sample(
          PlotSampleRequest(
            spec: PlotSpec(series: series),
            config: config,
            panZoom: const PanZoom(),
            size: size,
            revision: 1,
            phase: phase,
          ),
        );
        return (frame.series.single as SampledCurveSeries).curve.points.length;
      }

      expect(await count(PlotSamplingPhase.interactive), lessThan(2401));
      expect(await count(PlotSamplingPhase.settled), 2401);
    });

    test('implicit and contour grids are coarser while animating', () {
      final implicit = sample([
        ImplicitSeries(expression: 'x^2 + y^2 - 1'),
      ], phase: PlotSamplingPhase.interactive);
      final implicitSettled = sample([
        ImplicitSeries(expression: 'x^2 + y^2 - 1'),
      ], phase: PlotSamplingPhase.settled);
      final i = implicit.series.single as SampledImplicitSeries;
      final s = implicitSettled.series.single as SampledImplicitSeries;
      expect(i.grid.columns, lessThan(s.grid.columns));
      expect(s.grid.columns, greaterThanOrEqualTo(200));

      final contour = sample([
        ContourSeries(expression: 'sin(x)*cos(y)'),
      ], phase: PlotSamplingPhase.interactive);
      final contourSettled = sample([
        ContourSeries(expression: 'sin(x)*cos(y)'),
      ], phase: PlotSamplingPhase.settled);
      final c = contour.series.single as SampledContourSeries;
      final cs = contourSettled.series.single as SampledContourSeries;
      expect(c.grid.columns, lessThan(cs.grid.columns));

      // Interactive 2D cell count scales as sqrt(stepScale) per axis so total
      // cells track `stepScale` (~35%) rather than `stepScale^2` (~12%).
      final settledGeom = implicitGridGeometry(
        x: const AxisSpan(-5, 5),
        y: const AxisSpan(-5, 5),
        canvasWidth: 640,
        canvasHeight: 480,
        stepScale: 1.0,
      );
      final interactiveGeom = implicitGridGeometry(
        x: const AxisSpan(-5, 5),
        y: const AxisSpan(-5, 5),
        canvasWidth: 640,
        canvasHeight: 480,
        stepScale: 0.35,
      );
      final cellRatio =
          (interactiveGeom.gridXCount * interactiveGeom.gridYCount) /
          (settledGeom.gridXCount * settledGeom.gridYCount);
      expect(cellRatio, closeTo(0.35, 0.05));
    });

    test('interactive frames skip Brent POI refinement', () {
      final series = [FunctionSeries(expression: 'sin(6*x)')];
      final interactive = sample(series, phase: PlotSamplingPhase.interactive);
      final settled = sample(series, phase: PlotSamplingPhase.settled);
      final iXs = (interactive.series.single as SampledCurveSeries).curve.pois
          .map((p) => p.x)
          .toList();
      final sXs = (settled.series.single as SampledCurveSeries).curve.pois
          .map((p) => p.x)
          .toList();
      expect(iXs, isNotEmpty);
      expect(sXs, hasLength(iXs.length));
      // The settled frame refines each POI to Brent precision; the
      // interactive frame keeps the coarse detected sample position.
      expect(sXs, isNot(equals(iXs)));
    });

    test('domain predicates still clip on progressive frames', () {
      final frame = sample([
        ParametricSeries(
          xExpression: 't',
          yExpression: 't',
          tMin: '0',
          tMax: '4',
          domainPredicate: 't > 2',
        ),
      ], phase: PlotSamplingPhase.interactive);
      final points = (frame.series.single as SampledCurveSeries).curve.points
          .where((p) => p.valid)
          .toList();
      expect(points, isNotEmpty);
      expect(points.every((p) => p.x > 2), isTrue);
    });

    test('asymptote breaks survive the progressive fast path', () {
      // A jump larger than four viewport ranges must still split the stroke
      // even though refinement is skipped on an interactive frame.
      final frame = sample([
        ParametricSeries(
          xExpression: 't',
          yExpression: '1/(t - 3.2)',
          tMin: '3',
          tMax: '3.4',
        ),
      ], phase: PlotSamplingPhase.interactive);
      final curve = (frame.series.single as SampledCurveSeries).curve;
      expect(curve.segmentStarts.length, greaterThan(1));
    });
  });
}
