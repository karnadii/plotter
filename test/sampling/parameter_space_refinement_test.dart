// Parameter-space curves used to be sampled at a fixed point count for the
// whole t/θ range. Zooming in magnified a handful of samples into long
// straight chords (visible polygon faceting). The sampler now refines
// on-canvas segments in screen space; these guards pin that behaviour for
// both parametric and polar series.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  const size = Size(800, 600);
  final config = ResolvedConfig(
    viewport: const ViewportSpec(
      xMin: -1.35,
      xMax: 1.35,
      yMin: -1.35,
      yMax: 1.35,
      lockAspectRatio: true,
    ),
  );

  Future<SampledCurve> sample(PlotSeries series, double zoom) async {
    final sampler = SyncExpressionSampler(parser: MathParser());
    final frame = await sampler.sample(
      PlotSampleRequest(
        spec: PlotSpec(series: [series]),
        config: config,
        panZoom: PanZoom(zoom: zoom),
        size: size,
        revision: 1,
      ),
    );
    return (frame.series.single as SampledCurveSeries).curve;
  }

  /// Largest turn angle (degrees) at an on-canvas joint whose outgoing
  /// segment is longer than [minSegmentPx]. A polygonal curve has sharp
  /// turns on long segments; a smooth curve does not.
  double maxLongSegmentTurn(SampledCurve curve, PlotRenderContext ctx) {
    final pts = curve.points.where((p) => p.valid).toList();
    var maxTurn = 0.0;
    for (var i = 2; i < pts.length; i++) {
      final a = pts[i - 2];
      final b = pts[i - 1];
      final c = pts[i];
      final bx = ctx.mapX(b.x);
      final by = ctx.mapY(b.y);
      if (bx < 0 || bx > size.width || by < 0 || by > size.height) continue;
      final ax = ctx.mapX(a.x);
      final ay = ctx.mapY(a.y);
      final cx = ctx.mapX(c.x);
      final cy = ctx.mapY(c.y);
      final v1x = bx - ax;
      final v1y = by - ay;
      final v2x = cx - bx;
      final v2y = cy - by;
      final n1 = math.sqrt(v1x * v1x + v1y * v1y);
      final n2 = math.sqrt(v2x * v2x + v2y * v2y);
      if (n2 < 40 || n1 < 1e-6) continue;
      final cosAngle = (v1x * v2x + v1y * v2y) / (n1 * n2);
      final turn = math.acos(cosAngle.clamp(-1.0, 1.0));
      if (turn > maxTurn) maxTurn = turn;
    }
    return maxTurn * 180 / math.pi;
  }

  test('parametric 20π sweep stays smooth when zoomed 20×', () async {
    final curve = await sample(
      ParametricSeries(
        xExpression: 'cos(8*t)*cos(t)',
        yExpression: 'cos(8*t)*sin(t)',
        tMin: '0',
        tMax: '20 * pi',
      ),
      20,
    );
    final ctx = PlotRenderContext(config, const PanZoom(zoom: 20), size);
    // Before refinement the longest visible chords were ~930px with
    // sharp corners; now long on-canvas segments are nearly straight.
    expect(
      maxLongSegmentTurn(curve, ctx),
      lessThan(8),
      reason: 'long on-canvas segments must not form visible corners',
    );
  });

  test('polar sweep stays smooth when zoomed in', () async {
    final curve = await sample(
      PolarSeries(rExpression: 'sin(5*theta)', thetaMax: '8 * pi'),
      12,
    );
    final ctx = PlotRenderContext(config, const PanZoom(zoom: 12), size);
    expect(maxLongSegmentTurn(curve, ctx), lessThan(8));
  });

  test('refinement adds points only where zoom makes them necessary', () async {
    final wide = await sample(
      ParametricSeries(
        xExpression: 'cos(8*t)*cos(t)',
        yExpression: 'cos(8*t)*sin(t)',
        tMin: '0',
        tMax: '20 * pi',
      ),
      1,
    );
    final zoomed = await sample(
      ParametricSeries(
        xExpression: 'cos(8*t)*cos(t)',
        yExpression: 'cos(8*t)*sin(t)',
        tMin: '0',
        tMax: '20 * pi',
      ),
      20,
    );
    expect(
      zoomed.points.length,
      greaterThan(wide.points.length),
      reason: 'zooming in must densify the on-canvas portion of the curve',
    );
  });
}
