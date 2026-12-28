import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class RightYAndSelectionPage extends StatefulWidget {
  const RightYAndSelectionPage({super.key});

  @override
  State<RightYAndSelectionPage> createState() => _RightYAndSelectionPageState();
}

class _RightYAndSelectionPageState extends State<RightYAndSelectionPage> {
  final PlotController _controller = PlotController();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Two series with different units. We plot temperature in Celsius on
    // the left axis and a unitless "signal" on the right axis.
    final tempSeries = FunctionSeries(
      expression: '15 + 10 * sin(x * 0.5)',
      color: Colors.deepOrange,
      lineWidth: 2.5,
      label: 'Temperature (°C)',
    );
    final signalSeries = FunctionSeries(
      expression: '50 + 30 * cos(x * 0.3 + 1)',
      color: cs.primary,
      lineWidth: 2.5,
      label: 'Signal (a.u.)',
      yAxis: YAxisSide.right,
    );

    final spec = PlotSpec(series: [tempSeries, signalSeries]);

    return DemoScaffold(
      title: 'Right Y-Axis & Selection',
      controller: _controller,
      formula: 'left: °C , right: a.u.',
      description:
          'The temperature series scales to the left axis, the signal series '
          'to the right. Tap a series in the legend to dim the others.',
      controls: const [
        Text('Try', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 4),
        Text('• Tap a series name in the legend to highlight it.'),
        Text('• Double-click to reset the viewport.'),
        Text('• Use the dock buttons to zoom and enter fullscreen.'),
        SizedBox(height: 12),
        Text(
          'Series style.yAxis = YAxisSide.right is the toggle that moves '
          'a series onto the secondary axis.',
        ),
      ],
      plot: Plot(
        spec: spec,
        viewport: const ViewportSpec(
          xMin: 0,
          xMax: 4 * math.pi,
          yMin: 0,
          yMax: 30,
        ),
        rightYAxis: const SecondaryAxisSpec(
          yMin: 0,
          yMax: 100,
          style: AxisStyle(title: 'Signal', showTickLabels: true),
        ),
        xAxis: const AxisStyle(title: 'Time'),
        yAxis: const AxisStyle(title: 'Temperature'),
        grid: const CartesianGrid(showMinor: true),
        controller: _controller,
      ),
    );
  }
}
