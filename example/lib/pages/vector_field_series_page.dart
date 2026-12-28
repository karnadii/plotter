import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class VectorFieldSeriesPage extends StatefulWidget {
  const VectorFieldSeriesPage({super.key});
  @override
  State<VectorFieldSeriesPage> createState() => _VectorFieldSeriesPageState();
}

class _VectorFieldSeriesPageState extends State<VectorFieldSeriesPage> {
  final PlotController _controller = PlotController();

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Vector Field: Pendulum',
      formula: 'dx/dt = y, dy/dt = -sin(x)',
      description: 'Phase space of a simple pendulum showing stable equilibria (hanging down) and unstable equilibria (pointing up).',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            VectorFieldSeries(
              dxExpression: 'y',
              dyExpression: '-sin(x)',
              resolution: 15,
              normalize: true,
              style: const SeriesStyle(color: Colors.blueAccent),
            ),
          ],
        ),
        viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -5, yMax: 5),
        controller: _controller,
      ),
    );
  }
}
