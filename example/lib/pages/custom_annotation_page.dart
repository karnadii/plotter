import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// A host-defined annotation: a world-space beacon at (x, y).
final class BeaconAnnotation extends PlotAnnotation {
  /// Creates a beacon at the given world coordinates.
  const BeaconAnnotation(this.x, this.y);

  /// World X.
  final double x;

  /// World Y.
  final double y;

  @override
  List<Object?> get props => [x, y, color];
}

/// Demonstrates custom annotations with the public guard helpers.
class CustomAnnotationPage extends StatefulWidget {
  /// Creates the showcase.
  const CustomAnnotationPage({super.key});

  @override
  State<CustomAnnotationPage> createState() => _CustomAnnotationPageState();
}

class _CustomAnnotationPageState extends State<CustomAnnotationPage> {
  final PlotController _controller = PlotController();
  final _placed = <ui.Rect>[];
  ui.Canvas? _lastCanvas;
  PlotRenderContext? _lastCtx;

  @override
  void dispose() {
    _lastCanvas = null;
    _lastCtx = null;
    _placed.clear();
    _controller.dispose();
    super.dispose();
  }

  void _paintBeacon(
    ui.Canvas canvas,
    PlotRenderContext ctx,
    BeaconAnnotation annotation,
  ) {
    if (!identical(_lastCanvas, canvas) || !identical(_lastCtx, ctx)) {
      _lastCanvas = canvas;
      _lastCtx = ctx;
      _placed.clear();
    }
    if (!AnnotationPaintGuards.isPlottable(
      annotation.x,
      annotation.y,
      ctx.config.scale,
    )) {
      return;
    }
    final center = Offset(ctx.mapX(annotation.x), ctx.mapY(annotation.y));
    final rect = ui.Rect.fromCircle(center: center, radius: 7);
    if (AnnotationPaintGuards.claimRect(_placed, rect, 2) == null) return;
    canvas.drawCircle(center, 7, Paint()..color = const Color(0xFFF97316));
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      controller: _controller,
      title: 'Custom Annotation',
      formula: 'PlotAnnotation + AnnotationPaintGuards',
      description:
          'A host-defined beacon annotation painted through a per-plot '
          'AnnotationPainter. It reuses the public isPlottable / claimRect '
          'guards, so NaN/log culling and label collision match built-ins.',
      plot: Plot(
        spec: PlotSpec(
          series: [FunctionSeries(expression: 'sin(x)', label: 'sin(x)')],
        ),
        viewport: const ViewportSpec(xMin: -6, xMax: 6, yMin: -1.5, yMax: 1.5),
        annotations: const [
          BeaconAnnotation(0, 0),
          BeaconAnnotation(2, 1),
          BeaconAnnotation(-3, -1),
        ],
        renderers: PlotRenderers().withAnnotation<BeaconAnnotation>(
          _paintBeacon,
        ),
      ),
    );
  }
}
