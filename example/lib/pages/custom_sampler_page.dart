import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// A host-owned sampled representation with capability hooks.
final class HarmonicSample extends SampledSeries {
  /// Creates a sample for [source] with the given [amplitude].
  const HarmonicSample(super.source, this.amplitude);

  /// Peak height in world units.
  final double amplitude;

  @override
  ViewportRange? get xExtent => const ViewportRange(-6, 6);

  @override
  ViewportRange? get yExtent => ViewportRange(-amplitude, amplitude);
}

/// Draws [HarmonicSample] — custom data, custom renderer.
final class HarmonicRenderer extends SeriesRenderer {
  /// Creates the renderer.
  HarmonicRenderer();

  @override
  void render(
    ui.Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! HarmonicSample) return;
    final c = ctx;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final path = Path();
    for (var i = 0; i <= 300; i++) {
      final x = -6 + 12 * i / 300;
      final y = sampled.amplitude * (x / 6) * (x / 6) * (x / 6);
      final p = Offset(c.mapX(x), c.mapY(y));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path, paint);
  }
}

/// A sampler that ignores plotter's expression engine entirely.
final class HarmonicSampler implements PlotSampler {
  /// Creates a sampler with the given [amplitude].
  const HarmonicSampler(this.amplitude);

  /// Peak height emitted into the sample.
  final double amplitude;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    final series = [
      for (final source in request.spec.series)
        HarmonicSample(source, amplitude),
    ];
    return SynchronousFuture(
      PlotFrame(series: series, revision: request.revision),
    );
  }
}

/// Demonstrates the custom sampling + sampled-data + renderer.
class CustomSamplerPage extends StatefulWidget {
  /// Creates the showcase.
  const CustomSamplerPage({super.key});

  @override
  State<CustomSamplerPage> createState() => _CustomSamplerPageState();
}

class _CustomSamplerPageState extends State<CustomSamplerPage> {
  final PlotController _controller = PlotController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      controller: _controller,
      title: 'Custom Sampler',
      formula: r'PlotSampler → HarmonicSample (xExtent / yExtent)',
      description:
          'HarmonicSampler produces a host-defined SampledSeries whose '
          'capability hooks let it join auto-fit and snapping. Its renderer '
          'is supplied per plot via Plot.renderers — no global registration.',
      plot: Plot(
        spec: PlotSpec(series: [PointSeries(position: PlotPoint('0', '0'))]),
        viewport: const ViewportSpec.square(10),
        sampler: const HarmonicSampler(1.5),
        renderers: PlotRenderers(series: {HarmonicSample: HarmonicRenderer()}),
      ),
    );
  }
}
