import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/slope_field_series_renderer.dart';

/// Slope ticks are bare segments unless the series opts
/// into arrowheads. A direction field is undirected, so heads are
/// decoration — `showArrowheads: false` drops them while the ticks
/// stay. Pinned by dark-pixel counts on identical frames.
Future<int> _darkPixels(
  SlopeFieldSeries series,
  SampledSlopeFieldSeries sampled,
  ResolvedConfig config,
) async {
  const size = Size(400, 400);
  final ctx = PlotRenderContext(config, const PanZoom(), size);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
  SlopeFieldSeriesRenderer().render(
    canvas,
    ctx,
    sampled,
    const Color(0xFF000000),
  );
  final image = await recorder.endRecording().toImage(400, 400);
  addTearDown(image.dispose);
  final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  // Field ticks paint at 40% black (~153 gray): count non-white pixels
  // rather than dark ones.
  var painted = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    if (bytes[i] < 250) painted++;
  }
  return painted;
}

void main() {
  group('slope arrowhead flag', () {
    ResolvedConfig config() => ResolvedConfig().copyWith(
      viewport: const vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      ),
    );

    // A steady diagonal field: every tick is long enough for heads.
    List<SlopeFieldSample> field() => [
      for (var x = -4.0; x <= 4.0; x += 1.0)
        for (var y = -4.0; y <= 4.0; y += 1.0) SlopeFieldSample(x, y, 1.0, 1.0),
    ];

    test('opt-out drops heads but keeps ticks', () async {
      final cfg = config();
      final withHeads = await _darkPixels(
        SlopeFieldSeries(expression: '1'),
        SampledSlopeFieldSeries(
          SlopeFieldSeries(expression: '1'),
          field(),
          const [],
        ),
        cfg,
      );
      final bare = await _darkPixels(
        SlopeFieldSeries(expression: '1', showArrowheads: false),
        SampledSlopeFieldSeries(
          SlopeFieldSeries(expression: '1', showArrowheads: false),
          field(),
          const [],
        ),
        cfg,
      );
      expect(bare, greaterThan(0), reason: 'ticks must still paint');
      expect(
        withHeads,
        greaterThan(bare),
        reason: 'heads must add paint over bare ticks',
      );
    });

    test('showArrowheads participates in equality', () {
      expect(
        SlopeFieldSeries(expression: '1', showArrowheads: false),
        isNot(equals(SlopeFieldSeries(expression: '1'))),
      );
    });
  });
}
