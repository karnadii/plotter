import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class ContourSeriesPage extends StatefulWidget {
  const ContourSeriesPage({super.key});
  @override
  State<ContourSeriesPage> createState() => _ContourSeriesPageState();
}

class _ContourSeriesPageState extends State<ContourSeriesPage> {
  final PlotController _controller = PlotController();

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Contour Series',
      formula: 'Isolines of z = f(x,y)',
      description: 'A 2D contour plot of an implicit function.',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            ContourSeries(
              expression: 'sin(x) * cos(y)',
              levels: const [-0.5, 0.0, 0.5],
              style: const SeriesStyle(lineWidth: 1.5, color: Colors.blue),
            ),
          ],
        ),
        viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5),
        controller: _controller,
      ),
    );
  }
}
