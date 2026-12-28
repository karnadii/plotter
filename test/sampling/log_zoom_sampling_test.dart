import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/math/function_sampler_kernel.dart';

/// Log axes zoom in exponent space. The sampler must walk the whole visible
/// decade span, not just the top six decades, or curves vanish / render only
/// partially when the user zooms out.
void main() {
  Future<SampledCurveSeries> sample({
    required ScaleSpec scale,
    required ViewportSpec viewport,
    required String expression,
    required double zoom,
  }) async {
    final config = ResolvedConfig(scale: scale, viewport: viewport);
    final frame = await SyncExpressionSampler(parser: MathParser()).sample(
      PlotSampleRequest(
        spec: PlotSpec(series: [FunctionSeries(expression: expression)]),
        config: config,
        panZoom: PanZoom(zoom: zoom),
        size: const ui.Size(1000, 800),
        revision: 1,
        phase: PlotSamplingPhase.settled,
      ),
    );
    return frame.series.single as SampledCurveSeries;
  }

  test('log-X curve still spans the low decades after zooming out', () async {
    final curve = await sample(
      scale: ScaleSpec.logX,
      viewport: const ViewportSpec(
        xMin: 0.1,
        xMax: 1000,
        yMin: 0.5,
        yMax: 2000,
      ),
      expression: '10^x',
      zoom: 0.25,
    );
    final valid = curve.curve.points.where((p) => p.valid).toList();
    // 16 visible decades: the walk must reach well below x=1, and it must
    // produce a substantial curve. The old xMax*1e-6 floor produced zero
    // points here. Upper samples are legitimately clipped by the fixed Y
    // window (10^x explodes), so the high end is not asserted.
    expect(valid, isNotEmpty);
    expect(valid.first.x, lessThan(0.1));
    expect(valid.length, greaterThan(300));
  });

  test(
    'log-log curve spans the widened world range after zooming out',
    () async {
      final curve = await sample(
        scale: ScaleSpec.logLog,
        viewport: const ViewportSpec(
          xMin: 0.5,
          xMax: 100,
          yMin: 0.5,
          yMax: 12000,
        ),
        expression: 'x^2',
        zoom: 0.25,
      );
      final valid = curve.curve.points.where((p) => p.valid).toList();
      expect(valid, isNotEmpty);
      expect(valid.first.x, lessThan(1));
      expect(valid.last.x, greaterThan(10000));
    },
  );

  test('log walk domain is derived from decades, not world-range margin', () {
    // 40 visible decades after zooming out. The old world-space margin
    // pushed the lower bound negative and the walk started at xMax*1e-6.
    const logMin = -19.0;
    const logMax = 21.0;
    final domain = resolveWalkDomain(
      worldMin: 1e-19,
      worldMax: 1e21,
      logX: true,
      logMin: logMin,
      logRange: logMax - logMin,
    );
    expect(domain.lo, lessThan(1e-18));
    expect(domain.hi, greaterThan(1e20));
  });

  test('log decade grid spacing stays sane at non-unit zoom', () {
    final config = ResolvedConfig(
      scale: ScaleSpec.logX,
      viewport: const ViewportSpec(
        xMin: 0.1,
        xMax: 1000,
        yMin: 0.5,
        yMax: 2000,
      ),
    );
    for (final zoom in [0.25, 0.5, 1.0, 2.0, 4.0]) {
      final ctx = PlotRenderContext(
        config,
        PanZoom(zoom: zoom),
        const ui.Size(1000, 800),
      );
      expect(ctx.xGridSpacing, greaterThan(0));
      expect(ctx.xGridSpacing, lessThan(1000));
    }
  });
}
