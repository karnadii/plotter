// Pan/zoom of a linear plot re-projects the cached solid path with one native
// transform instead of rebuilding it point by point. The result must match an
// exact rebuild, and anything the affine map cannot describe must rebuild.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/drawing/curve_path_cache.dart';

SampledCurve _sine() => SampledCurve(
  [
    for (var i = 0; i <= 400; i++)
      SampledPoint(
        x: -6 + 12 * i / 400,
        y: math.sin(-6 + 12 * i / 400),
        valid: true,
      ),
  ],
  const [0],
);

ResolvedConfig _config({ScaleSpec? scale}) => ResolvedConfig(
  viewport: const ViewportSpec(
    xMin: -5,
    xMax: 5,
    yMin: -3,
    yMax: 3,
    lockAspectRatio: false,
  ),
  scale: scale ?? const ScaleSpec(),
);

PlotRenderContext _ctx(ResolvedConfig config, PanZoom position) =>
    PlotRenderContext(config, position, const Size(400, 300));

/// Skia paths are float32, so agreement is judged at a thousandth of a pixel.
const double _tol = 1e-3;

void _expectSameGeometry(Path actual, Path expected) {
  final a = actual.getBounds();
  final e = expected.getBounds();
  expect(a.left, closeTo(e.left, _tol));
  expect(a.top, closeTo(e.top, _tol));
  expect(a.right, closeTo(e.right, _tol));
  expect(a.bottom, closeTo(e.bottom, _tol));
  final am = actual.computeMetrics().first;
  final em = expected.computeMetrics().first;
  expect(am.length, closeTo(em.length, 10 * _tol));
  for (final fraction in [0.0, 0.17, 0.5, 0.83, 1.0]) {
    final at = am.getTangentForOffset(am.length * fraction)!.position;
    final et = em.getTangentForOffset(em.length * fraction)!.position;
    expect(at.dx, closeTo(et.dx, _tol));
    expect(at.dy, closeTo(et.dy, _tol));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('affine reprojection of solid curve paths', () {
    test('a pan matches an exact rebuild and reuses the anchor', () {
      final curve = _sine();
      final config = _config();
      final base = _ctx(config, const PanZoom());
      final panned = _ctx(config, const PanZoom(panX: 0.3, panY: -0.2));

      final first = cachedCurvePath(curve, base, YAxisSide.left);
      final moved = cachedCurvePath(curve, panned, YAxisSide.left);

      expect(identical(first, moved), isFalse);
      _expectSameGeometry(moved, curve.buildPath(panned, YAxisSide.left));
    });

    test('a zoom within 2x matches an exact rebuild', () {
      final curve = _sine();
      final config = _config();
      final base = _ctx(config, const PanZoom());
      final zoomed = _ctx(config, const PanZoom(zoom: 1.6));

      cachedCurvePath(curve, base, YAxisSide.left);
      final moved = cachedCurvePath(curve, zoomed, YAxisSide.left);

      _expectSameGeometry(moved, curve.buildPath(zoomed, YAxisSide.left));
    });

    test('a long gesture does not accumulate error', () {
      final curve = _sine();
      final config = _config();
      cachedCurvePath(curve, _ctx(config, const PanZoom()), YAxisSide.left);

      late PlotRenderContext last;
      late Path moved;
      for (var i = 1; i <= 300; i++) {
        last = _ctx(config, PanZoom(zoom: 1 + 0.002 * i, panX: 0.01 * i));
        moved = cachedCurvePath(curve, last, YAxisSide.left);
      }
      _expectSameGeometry(moved, curve.buildPath(last, YAxisSide.left));
    });

    test('a zoom beyond 2x rebuilds exactly', () {
      final curve = _sine();
      final config = _config();
      cachedCurvePath(curve, _ctx(config, const PanZoom()), YAxisSide.left);
      final far = _ctx(config, const PanZoom(zoom: 5));
      final rebuilt = cachedCurvePath(curve, far, YAxisSide.left);

      _expectSameGeometry(rebuilt, curve.buildPath(far, YAxisSide.left));
    });

    test('log axes have no affine form and rebuild', () {
      final curve = SampledCurve(
        [
          for (var i = 1; i <= 200; i++)
            SampledPoint(x: i * 0.1, y: i * 0.1, valid: true),
        ],
        const [0],
      );
      final config = _config(
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
      );
      final base = _ctx(config, const PanZoom());
      final panned = _ctx(config, const PanZoom(panX: 0.2));
      expect(panned.affineFrom(base), isNull);

      cachedCurvePath(curve, base, YAxisSide.left);
      final path = cachedCurvePath(curve, panned, YAxisSide.left);
      _expectSameGeometry(path, curve.buildPath(panned, YAxisSide.left));
    });

    test('dashed paths never reproject (dash phase is screen-space)', () {
      final curve = _sine();
      final config = _config();
      final base = _ctx(config, const PanZoom());
      final panned = _ctx(config, const PanZoom(panX: 0.3));

      cachedCurvePath(curve, base, YAxisSide.left, dashPattern: const [4, 4]);
      final dashed = cachedCurvePath(
        curve,
        panned,
        YAxisSide.left,
        dashPattern: const [4, 4],
      );
      final exact = curve.buildDashedPath(panned, YAxisSide.left, const [4, 4]);
      expect(
        dashed.computeMetrics().length,
        exact.computeMetrics().length,
        reason: 'dash segments must be recomputed for the new projection',
      );
    });

    test('affineFrom is the identity for equal contexts', () {
      final config = _config();
      final a = _ctx(config, const PanZoom());
      final affine = a.affineFrom(a)!;
      expect(affine.sx, closeTo(1, 1e-12));
      expect(affine.sy, closeTo(1, 1e-12));
      expect(affine.tx, closeTo(0, 1e-9));
      expect(affine.ty, closeTo(0, 1e-9));
    });
  });
}
