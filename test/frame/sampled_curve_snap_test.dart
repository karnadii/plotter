import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Guards for [SampledCurve.findNearest] snapping, the shared sampling walk
/// iterator, and the defensive-copy factories of the sampling value types.
/// Positions are derived from the live projection so the snapping tests do
/// not depend on padding constants.
PlotRenderContext _ctx() {
  final config = ResolvedConfig(
    viewport: const ViewportSpec(
      xMin: -10,
      xMax: 10,
      yMin: -10,
      yMax: 10,
      lockAspectRatio: false,
    ),
  );
  return PlotRenderContext(config, const PanZoom(), const Size(400, 300));
}

void main() {
  group('SampledCurve.findNearest — POI magnet', () {
    test('admits a POI in the 1.5x band beyond maxDistance', () {
      final ctx = _ctx();
      final pxPerUnit = ctx.mapX(1) - ctx.mapX(0);
      final centerX = ctx.mapX(0);
      final centerY = ctx.mapY(0);

      // 25 px from the cursor: outside maxDistance (20), inside the
      // documented 1.5x magnet radius (30).
      final poi = SampledPoint(
        x: 25.0 / pxPerUnit,
        y: 0,
        valid: true,
        poiKind: PoiKind.root,
      );
      // Generic samples sit far above the cursor so none of them competes.
      final generic = <SampledPoint>[
        for (var x = -10.0; x <= 10.0; x += 2.0)
          SampledPoint(x: x, y: 8, valid: true),
      ];
      final curve = SampledCurve(generic, const [0], pois: [poi]);

      final hit = curve.findNearest(
        Offset(centerX, centerY),
        ctx,
        YAxisSide.left,
      );

      expect(hit, same(poi));
      expect(hit!.poiKind, PoiKind.root);
    });

    test('a strictly closer generic sample displaces a band POI', () {
      final ctx = _ctx();
      final pxPerUnit = ctx.mapX(1) - ctx.mapX(0);
      final centerX = ctx.mapX(0);
      final centerY = ctx.mapY(0);

      final poi = SampledPoint(
        x: 25.0 / pxPerUnit,
        y: 0,
        valid: true,
        poiKind: PoiKind.root,
      );
      final near = SampledPoint(x: 5.0 / pxPerUnit, y: 0, valid: true);
      final curve = SampledCurve([near], const [0], pois: [poi]);

      final hit = curve.findNearest(
        Offset(centerX, centerY),
        ctx,
        YAxisSide.left,
      );

      expect(hit, same(near));
    });
  });

  group('SampledCurve.findNearest — non-monotonic x', () {
    test(
      'finds the true nearest sample when endpoints increase but x folds',
      () {
        final ctx = _ctx();
        final points = <SampledPoint>[
          const SampledPoint(x: -10, y: 0, valid: true),
          const SampledPoint(x: -9, y: 0, valid: true),
          const SampledPoint(x: -8, y: 0, valid: true),
          const SampledPoint(x: 9, y: 0, valid: true),
          const SampledPoint(x: -10, y: 0, valid: true),
          const SampledPoint(x: 10, y: 0, valid: true),
        ];
        final curve = SampledCurve(points, const [0]);

        // First and last samples increase in x (-10 -> 10), so checking only
        // the endpoints takes the binary-search branch. The true nearest point
        // is index 3, hidden behind a fold to x = -10 at index 4.
        final nearest = curve.findNearest(
          Offset(ctx.mapX(9), ctx.mapY(0)),
          ctx,
          YAxisSide.left,
        );

        expect(nearest, same(points[3]));
        expect(nearest!.x, 9);
      },
    );
  });

  group('defensive-copy factories', () {
    test('PlotParameters.from isolates later map mutations', () {
      final source = <String, double>{'a': 1};
      final params = PlotParameters.from(source);
      source['a'] = 2;

      expect(params['a'], 1);
      expect(params.values, hasLength(1));
    });

    test('PlotSpec.from isolates later list mutations', () {
      final series = FunctionSeries(expression: 'x');
      final source = <PlotSeries>[series];
      final spec = PlotSpec.from(source);
      source.clear();

      expect(spec.series, hasLength(1));
      expect(spec.series.single, same(series));
    });
  });
}
