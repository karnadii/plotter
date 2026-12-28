import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Categorical bars plus a profit/loss series with signed lengths.
///
/// Two BarChartSeries share the same categorical x-axis. The blue
/// series uses positive lengths (revenue), the green/red series
/// uses signed lengths to distinguish gain vs. loss days.
class BarChartSeriesPage extends StatefulWidget {
  const BarChartSeriesPage({super.key});
  @override
  State<BarChartSeriesPage> createState() => _BarChartSeriesPageState();
}

class _BarChartSeriesPageState extends State<BarChartSeriesPage> {
  final PlotController _controller = PlotController();

  static const _revenue = <BarChartItem>[
    BarChartItem(position: 1, length: 22),
    BarChartItem(position: 2, length: 38),
    BarChartItem(position: 3, length: 17),
    BarChartItem(position: 4, length: 31),
    BarChartItem(position: 5, length: 26),
    BarChartItem(position: 6, length: 44),
  ];

  static const _pnl = <BarChartItem>[
    BarChartItem(position: 1, length: 4.2),
    BarChartItem(position: 2, length: -1.8),
    BarChartItem(position: 3, length: 6.5),
    BarChartItem(position: 4, length: -3.1),
    BarChartItem(position: 5, length: 2.7),
    BarChartItem(position: 6, length: 5.4),
  ];

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Bar Chart Series',
      formula: 'BarChartItem(position, length)',
      description:
          'Categorical bars with one positive series (revenue, blue) and '
          'one signed-length series (P&L, green / red). '
          'Lengths can be negative for profit/loss style charts.',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            BarChartSeries(
              label: 'Revenue',
              bars: _revenue,
              barWidth: 0.35,
              style: const SeriesStyle(color: Color(0xFF1D4ED8)),
            ),
            BarChartSeries(
              label: 'P&L',
              bars: _pnl,
              barWidth: 0.35,
              style: const SeriesStyle(color: Color(0xFF16A34A)),
            ),
          ],
        ),
        viewport: const ViewportSpec(
          xMin: 0,
          xMax: 7,
          yMin: -6,
          yMax: 50,
          lockAspectRatio: false,
        ),
        grid: const CartesianGrid(showMinor: true),
        controller: _controller,
      ),
    );
  }
}
