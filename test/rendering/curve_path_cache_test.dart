import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/drawing/curve_path_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final curve = SampledCurve(
    const [
      SampledPoint(x: -1, y: 0, valid: true),
      SampledPoint(x: 0, y: 1, valid: true),
      SampledPoint(x: 1, y: 0, valid: true),
    ],
    const [0],
  );

  ResolvedConfig config() => ResolvedConfig(
    viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
  );

  test('reuses projected dashed geometry for equivalent inputs', () {
    final firstConfig = config();
    final firstContext = PlotRenderContext(
      firstConfig,
      const PanZoom(),
      const Size(400, 300),
    );
    final secondContext = PlotRenderContext(
      firstConfig,
      const PanZoom(),
      const Size(400, 300),
    );

    final first = cachedCurvePath(
      curve,
      firstContext,
      YAxisSide.left,
      dashPattern: const [4, 4],
    );
    final second = cachedCurvePath(
      curve,
      secondContext,
      YAxisSide.left,
      dashPattern: const [4, 4],
    );

    expect(identical(first, second), isTrue);
  });

  test('invalidates projected geometry when render inputs change', () {
    final baseConfig = config();
    final baseContext = PlotRenderContext(
      baseConfig,
      const PanZoom(),
      const Size(400, 300),
    );
    final zoomedContext = PlotRenderContext(
      baseConfig,
      const PanZoom(zoom: 2),
      const Size(400, 300),
    );

    final first = cachedCurvePath(
      curve,
      baseContext,
      YAxisSide.left,
      dashPattern: const [4, 4],
    );
    final changedPattern = cachedCurvePath(
      curve,
      baseContext,
      YAxisSide.left,
      dashPattern: const [6, 4],
    );
    final changedViewport = cachedCurvePath(
      curve,
      zoomedContext,
      YAxisSide.left,
      dashPattern: const [6, 4],
    );

    expect(identical(first, changedPattern), isFalse);
    expect(identical(changedPattern, changedViewport), isFalse);
  });

  test('caches solid paths through the same projection lane', () {
    final cfg = config();
    final context = PlotRenderContext(
      cfg,
      const PanZoom(),
      const Size(400, 300),
    );

    final first = cachedCurvePath(curve, context, YAxisSide.left);
    final second = cachedCurvePath(curve, context, YAxisSide.left);

    expect(identical(first, second), isTrue);
  });
}
