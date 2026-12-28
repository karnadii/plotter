import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// A host-defined series: its data lives in [TriangleWaveSeries] and its
/// drawing lives in [TriangleWaveRenderer]. No changes to plotter are needed.
class TriangleWaveSeries extends PlotSeries {
  /// Creates a triangle wave with the given [amplitude] and [period].
  TriangleWaveSeries({this.amplitude = 1, this.period = 2, super.label});

  /// Peak height in world units.
  final double amplitude;

  /// Full period in world units.
  final double period;

  @override
  List<Object?> get props => [amplitude, period, ...baseProps];

  @override
  String defaultLabel(int index) => 'triangle(amp=$amplitude, period=$period)';
}

/// Draws [TriangleWaveSeries] as an analytic polyline in canvas space.
class TriangleWaveRenderer extends SeriesRenderer {
  /// Creates the renderer.
  TriangleWaveRenderer();

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    final source = sampled.source;
    if (source is! TriangleWaveSeries) return;
    final c = ctx;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final path = Path();
    const steps = 400;
    for (var i = 0; i <= steps; i++) {
      final x = -6 + 12 * i / steps;
      final phase = (x / source.period) % 1;
      final y = source.amplitude * (4 * (phase - 0.5).abs() - 1);
      final point = Offset(c.mapX(x), c.mapY(y));
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(path, paint);
  }
}

/// Demonstrates a series of your own, from its values to its renderer.
class CustomSeriesPage extends StatefulWidget {
  /// Creates the showcase.
  const CustomSeriesPage({super.key});

  @override
  State<CustomSeriesPage> createState() => _CustomSeriesPageState();
}

class _CustomSeriesPageState extends State<CustomSeriesPage> {
  final PlotController _controller = PlotController();
  // One instance for the page's lifetime: Plot compares `renderers`, so a
  // fresh map per build would count as a config change every time.
  final PlotRenderers _renderers = PlotRenderers(
    series: {TriangleWaveSeries: TriangleWaveRenderer()},
  );
  double _amplitude = 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      controller: _controller,
      title: 'Custom Series',
      formula: 'class TriangleWaveSeries extends PlotSeries',
      description:
          'A host-defined data model plus a SeriesRenderer passed to this plot '
          'through PlotRenderers. Changing the amplitude rebuilds the series and re-renders '
          'it — no plotter fork required.',
      controls: [
        Slider(
          value: _amplitude,
          min: 0.2,
          max: 2,
          onChanged: (value) => setState(() => _amplitude = value),
        ),
      ],
      plot: Plot(
        spec: PlotSpec(
          series: [
            TriangleWaveSeries(amplitude: _amplitude, label: 'triangle wave'),
          ],
        ),
        viewport: const ViewportSpec(xMin: -6, xMax: 6, yMin: -2.5, yMax: 2.5),
        renderers: _renderers,
        controller: _controller,
      ),
    );
  }
}
