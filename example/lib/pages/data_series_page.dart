import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class DataSeriesPage extends StatefulWidget {
  const DataSeriesPage({super.key});

  @override
  State<DataSeriesPage> createState() => _DataSeriesPageState();
}

class _DataSeriesPageState extends State<DataSeriesPage>
    with SingleTickerProviderStateMixin {
  final PlotController _controller = PlotController();
  late final AnimationController _shapeAnimation;

  @override
  void initState() {
    super.initState();
    _shapeAnimation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    if (!SemanticsBinding.instance.disableAnimations) _shapeAnimation.repeat();
  }

  @override
  void dispose() {
    _shapeAnimation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final starPolygon = <Offset>[
      const Offset(0, 8),
      const Offset(2.5, 2.5),
      const Offset(8, 2.5),
      const Offset(3.5, -1),
      const Offset(5, -7),
      const Offset(0, -3.5),
      const Offset(-5, -7),
      const Offset(-3.5, -1),
      const Offset(-8, 2.5),
      const Offset(-2.5, 2.5),
    ];

    final scatterPoints = List.generate(
      100,
      (i) => Offset(
        (8 - i * 0.05) * math.cos(i * 0.4),
        (8 - i * 0.05) * math.sin(i * 0.4),
      ),
    );

    return AnimatedBuilder(
      animation: _shapeAnimation,
      builder: (context, _) => DemoScaffold(
        title: 'Polygons & Data',
        controller: _controller,
        formula: '{ (xₖ, yₖ) }',
        description:
            'Discrete points plus an independently filled, rotating polygon.',
        plot: Plot(
          spec: PlotSpec(
            series: [
              DataSeries(
                data: starPolygon,
                closed: true,
                filled: true,
                showLines: true,
                showPoints: false,
                color: const Color(0xFFDC143C),
                lineWidth: 2.5,
                dashPattern: const [8, 4],
                style: SeriesStyle(
                  fillColor: theme.colorScheme.onSurface,
                  fillOpacity: 0.18,
                ),
                transform: DataSeriesTransform(
                  rotation: _shapeAnimation.value * 2 * math.pi,
                ),
                label: 'Animated Star',
              ),
              DataSeries(
                data: scatterPoints,
                showPoints: true,
                showLines: false,
                color: Colors.deepPurpleAccent,
                lineWidth: 3,
                label: 'Spiral Scatter',
              ),
              TextSeries(
                text: 'Spiral Core',
                position: PlotPoint('8', '0'),
                fontSize: 14,
                color: Colors.deepPurpleAccent,
                textAlign: TextAlign.left,
                offset: const Offset(10, -10),
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: true,
          ),
          grid: CartesianGrid(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            minorColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
            showMinor: true,
          ),
          controller: _controller,
        ),
      ),
    );
  }
}
