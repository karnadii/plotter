import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/custom_annotation_page.dart';
import 'package:plotter_example/pages/custom_chrome_page.dart';
import 'package:plotter_example/pages/custom_parser_page.dart';
import 'package:plotter_example/pages/custom_sampler_page.dart';

void main() {
  Future<void> pumpPage(WidgetTester tester, Widget page, String title) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pump();
    expect(find.text(title), findsOneWidget);
    expect(find.byType(Plot), findsOneWidget);
  }

  testWidgets('custom parser page samples a host grammar', (tester) async {
    await pumpPage(tester, const CustomParserPage(), 'Custom Parser');
  });

  testWidgets('custom sampler page renders host sampled data', (tester) async {
    await pumpPage(tester, const CustomSamplerPage(), 'Custom Sampler');
  });

  testWidgets('custom chrome page replaces only two passes', (tester) async {
    await pumpPage(tester, const CustomChromePage(), 'Custom Chrome');
  });

  testWidgets('custom annotation page paints host beacons across repaints', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpPage(tester, const CustomAnnotationPage(), 'Custom Annotation');

    final plot = tester.widget<Plot>(find.byType(Plot));
    final painter = plot.renderers.annotations[BeaconAnnotation];
    expect(painter, isNotNull);

    Future<int> orangePixels(PlotRenderContext ctx) async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)
        ..drawRect(
          const Rect.fromLTWH(0, 0, 400, 300),
          Paint()..color = Colors.white,
        );
      for (final ann in plot.annotations) {
        painter!(canvas, ctx, ann);
      }
      final img = await recorder.endRecording().toImage(400, 300);
      addTearDown(img.dispose);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      var count = 0;
      for (var i = 0; i < bytes.length; i += 4) {
        if (bytes[i] != 255 || bytes[i + 1] != 255 || bytes[i + 2] != 255) {
          count++;
        }
      }
      return count;
    }

    final cfg = ResolvedConfig(viewport: plot.viewport ?? const ViewportSpec());
    final counts = await tester.runAsync(() async {
      final p1 = await orangePixels(
        PlotRenderContext(cfg, const PanZoom(), const Size(400, 300)),
      );
      final p2 = await orangePixels(
        PlotRenderContext(cfg, const PanZoom(), const Size(400, 300)),
      );
      return (p1, p2);
    });
    expect(counts!.$1, greaterThan(100));
    expect(counts.$2, equals(counts.$1));
  });
}
