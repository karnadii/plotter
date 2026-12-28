import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class HeatmapSeriesPage extends StatefulWidget {
  const HeatmapSeriesPage({super.key});
  @override
  State<HeatmapSeriesPage> createState() => _HeatmapSeriesPageState();
}

class _HeatmapSeriesPageState extends State<HeatmapSeriesPage> {
  final PlotController _controller = PlotController();

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Heatmap Series',
      formula: 'Scalar field mapping',
      description: 'Heatmap showing z = f(x,y).',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            HeatmapSeries(
              expression: 'sin(x) + cos(y)',
              resolution: 30,
              minZ: -2,
              maxZ: 2,
            ),
          ],
        ),
        viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5),
        controller: _controller,
      ),
    );
  }
}
