import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Replaces the grid pass with horizontal-only rules.
final class HorizontalRulesRenderer extends GridChromeRenderer {
  /// Creates the override.
  const HorizontalRulesRenderer() : super();

  @override
  void render(Canvas canvas, PlotRenderContext context) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x22000000)
      ..strokeWidth = 1;
    for (var i = -5; i <= 5; i++) {
      final y = context.mapY(i.toDouble());
      canvas.drawLine(
        Offset(context.dataRect.left, y),
        Offset(context.dataRect.right, y),
        paint,
      );
    }
  }
}

/// Replaces the label pass with a single caption in the data rect.
final class CaptionLabelRenderer extends LabelChromeRenderer {
  /// Creates the override.
  const CaptionLabelRenderer() : super();

  @override
  void render(Canvas canvas, PlotRenderContext context) {
    final painter = TextPainter(
      text: const TextSpan(
        text: 'host chrome override',
        style: TextStyle(color: Colors.deepOrange, fontSize: 13),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, context.dataRect.topLeft + const Offset(8, 8));
  }
}

/// Demonstrates per-plot chrome pass replacement.
class CustomChromePage extends StatefulWidget {
  /// Creates the showcase.
  const CustomChromePage({super.key});

  @override
  State<CustomChromePage> createState() => _CustomChromePageState();
}

class _CustomChromePageState extends State<CustomChromePage> {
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
      title: 'Custom Chrome',
      formula: 'Plot(renderers: PlotRenderers(chrome: {...}))',
      description:
          'The grid and label passes are replaced for this plot only. '
          'Axis lines keep their built-in renderer because only two pass '
          'types are overridden.',
      plot: Plot(
        spec: PlotSpec(
          series: [
            FunctionSeries(
              expression: 'sin(x)',
              color: Colors.teal,
              label: 'sin(x)',
            ),
          ],
        ),
        viewport: const ViewportSpec(xMin: -6, xMax: 6, yMin: -1.5, yMax: 1.5),
        renderers: PlotRenderers(
          chrome: {
            ChromeLayer.grid: const HorizontalRulesRenderer(),
            ChromeLayer.labels: const CaptionLabelRenderer(),
          },
        ),
      ),
    );
  }
}
