import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class VectorSeriesPage extends StatefulWidget {
  const VectorSeriesPage({super.key});
  @override
  State<VectorSeriesPage> createState() => _VectorSeriesPageState();
}

class _VectorSeriesPageState extends State<VectorSeriesPage> {
  final PlotController _controller = PlotController();

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Vector Series',
      formula: 'Discrete vectors',
      description: 'Arrows showing dx/dy from x/y.',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            VectorSeries(
              label: 'Force Vectors',
              vectors: [
                VectorItem.at(x: 0.0, y: 0.0, dx: 1.0, dy: 1.0),
                VectorItem.at(x: 1.0, y: 1.0, dx: 0.0, dy: 1.0),
                VectorItem.at(x: 0.0, y: 0.0, dx: -1.0, dy: 0.5),
                VectorItem.at(x: -1.0, y: 0.5, dx: -0.5, dy: -1.5),
                VectorItem.at(x: -2.0, y: -2.0, dx: 1.0, dy: -0.5),
              ],
              color: Colors.blue,
              arrowLength: 12.0,
              lineWidth: 2.0,
            ),
            VectorSeries(
              label: 'Electric Field Samples',
              vectors: [
                VectorItem.at(x: 2.0, y: -1.0, dx: 0.8, dy: 0.2),
                VectorItem.at(x: 2.0, y: -2.0, dx: 0.6, dy: 0.4),
                VectorItem.at(x: 3.0, y: -1.5, dx: 0.2, dy: 0.8),
              ],
              color: Colors.orange,
              arrowLength: 8.0,
            ),
          ],
        ),
        viewport: const ViewportSpec(
          xMin: -3.0,
          xMax: 4.0,
          yMin: -3.0,
          yMax: 3.0,
        ),
        controller: _controller,
      ),
    );
  }
}
