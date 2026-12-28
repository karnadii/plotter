import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class NumberLineSeriesPage extends StatefulWidget {
  const NumberLineSeriesPage({super.key});
  @override
  State<NumberLineSeriesPage> createState() => _NumberLineSeriesPageState();
}

class _NumberLineSeriesPageState extends State<NumberLineSeriesPage> {
  final PlotController _controller = PlotController();

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Number Line',
      formula: '1D Inequalities',
      description: 'A 1D number line segment.',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            NumberLineSeries(
              min: '-2',
              max: '3',
              minInclusive: true,
              maxInclusive: false,
              yLevel: '0',
              style: const SeriesStyle(lineWidth: 3.0, color: Colors.green),
            ),
          ],
        ),
        viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5),
        controller: _controller,
      ),
    );
  }
}
