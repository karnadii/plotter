import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class SlopeFieldSeriesPage extends StatefulWidget {
  const SlopeFieldSeriesPage({super.key});
  @override
  State<SlopeFieldSeriesPage> createState() => _SlopeFieldSeriesPageState();
}

class _SlopeFieldSeriesPageState extends State<SlopeFieldSeriesPage> {
  final PlotController _controller = PlotController();

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'ODE Field: Population Growth',
      formula: "dP/dt = r*P*(1 - P/K)",
      description: 'Logistic population growth model (K=10, r=1) showing how different initial populations converge to the carrying capacity.',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            SlopeFieldSeries(
              expression: 'y * (1 - y/10)',
              resolution: 15,
              initialConditions: const [
                Offset(0, 1),
                Offset(0, 5),
                Offset(0, 14),
                Offset(0, 20),
              ],
              style: const SeriesStyle(color: Colors.teal, lineWidth: 2),
            ),
          ],
        ),
        viewport: const ViewportSpec(xMin: 0, xMax: 10, yMin: 0, yMax: 15),
        controller: _controller,
      ),
    );
  }
}
