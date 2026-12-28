import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class LogDatetimePage extends StatefulWidget {
  const LogDatetimePage({super.key});

  @override
  State<LogDatetimePage> createState() => _LogDatetimePageState();
}

class _LogDatetimePageState extends State<LogDatetimePage> {
  int _selectedScale = 0;
  final PlotController _controller = PlotController();

  static final _scales = [
    _ScaleChoice('logX', 'y = 10^x', ScaleSpec.logX),
    _ScaleChoice('logY', 'y = e^x (log Y)', ScaleSpec.logY),
    _ScaleChoice('logLog', 'y = x² (log X + log Y)', ScaleSpec.logLog),
    _ScaleChoice('dateTime', 'DateTime X (timestamps)', ScaleSpec.dateTimeX),
  ];

  @override
  Widget build(BuildContext context) {
    final choice = _scales[_selectedScale];
    final (series, viewport) = switch (_selectedScale) {
      0 => (
        [
          FunctionSeries(
            expression: '10^x',
            color: Colors.deepPurple,
            lineWidth: 2,
          ),
        ],
        const ViewportSpec(xMin: 0.1, xMax: 1000, yMin: 0.5, yMax: 2000),
      ),
      1 => (
        [
          FunctionSeries(
            expression: 'exp(x)',
            color: Colors.deepOrange,
            lineWidth: 2,
          ),
        ],
        const ViewportSpec(xMin: 0, xMax: 8, yMin: 0.5, yMax: 5000),
      ),
      2 => (
        [FunctionSeries(expression: 'x^2', color: Colors.teal, lineWidth: 2)],
        const ViewportSpec(xMin: 0.5, xMax: 100, yMin: 0.5, yMax: 12000),
      ),
      _ => _dateTimeSeries(),
    };

    return DemoScaffold(
      title: 'Log & DateTime Scales',
      controller: _controller,
      formula: choice.formula,
      description: 'Switch scales to see how the axes transform.',
      controls: [
        SegmentedButton<int>(
          segments: _scales
              .asMap()
              .entries
              .map(
                (e) =>
                    ButtonSegment<int>(value: e.key, label: Text(e.value.name)),
              )
              .toList(),
          selected: {_selectedScale},
          onSelectionChanged: (s) => setState(() => _selectedScale = s.first),
        ),
        const SizedBox(height: 8),
        Text(
          _descriptionFor(_selectedScale),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
      plot: Plot(
        spec: PlotSpec(series: series),
        viewport: viewport,
        scale: choice.scale,
        grid: const CartesianGrid(showMinor: true),
        controller: _controller,
      ),
    );
  }

  (List<PlotSeries>, ViewportSpec) _dateTimeSeries() {
    // Use a fixed reference epoch so the example renders deterministically.
    const epoch = 1700000000000; // 2023-11-14T22:13:20Z
    final timestamps = [
      epoch,
      epoch + 86400000,
      epoch + 2 * 86400000,
      epoch + 3 * 86400000,
      epoch + 4 * 86400000,
      epoch + 5 * 86400000,
      epoch + 6 * 86400000,
    ];
    final values = [12, 18, 14, 22, 28, 25, 30];
    final data = [
      for (var i = 0; i < timestamps.length; i++)
        Offset(timestamps[i].toDouble(), values[i].toDouble()),
    ];
    return (
      [
        DataSeries(
          data: data,
          showPoints: true,
          showLines: true,
          color: Colors.indigo,
          lineWidth: 2,
          label: 'Weekly measurement',
        ),
      ],
      ViewportSpec(
        xMin: epoch.toDouble(),
        xMax: (epoch + 7 * 86400000).toDouble(),
        yMin: 0,
        yMax: 35,
      ),
    );
  }

  String _descriptionFor(int index) => switch (index) {
    0 =>
      'X is log10. Y stays linear. Note the y-intercept at x=0 starts '
          'above 0 because log axes cannot show 0 or negatives.',
    1 =>
      'Y is log10. Use this for exponential growth. The y-axis labels '
          'show decade ticks (1, 10, 100, 1000).',
    2 => 'Both axes logarithmic. Power laws (y=x^n) become straight lines.',
    3 =>
      'X axis treats values as Unix milliseconds and renders them as '
          'dates. Use Offset(xMs, y).',
    _ => '',
  };
}

class _ScaleChoice {
  final String name;
  final String formula;
  final ScaleSpec scale;
  const _ScaleChoice(this.name, this.formula, this.scale);
}
