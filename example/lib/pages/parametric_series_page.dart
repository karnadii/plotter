import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class ParametricSeriesPage extends StatefulWidget {
  const ParametricSeriesPage({super.key});

  @override
  State<ParametricSeriesPage> createState() => _ParametricSeriesPageState();
}

class _ParametricSeriesPageState extends State<ParametricSeriesPage> {
  int _selectedExample = 0;
  final PlotController _controller = PlotController();

  static final _examples = [
    _ParametricExample(
      name: 'Lissajous (1:1)',
      series: [
        ParametricSeries(
          xExpression: 'sin(3*t)',
          yExpression: 'sin(4*t)',
          tMin: '0',
          tMax: '2 * pi',
          label: 'Lissajous',
          color: Colors.amber,
          lineWidth: 3,
        ),
      ],
      viewport: ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
    ),
    _ParametricExample(
      name: 'Lissajous (4:3)',
      series: [
        ParametricSeries(
          xExpression: '4*sin(3*t)',
          yExpression: '3*sin(4*t)',
          tMin: '0',
          tMax: '2 * pi',
          label: 'Lissajous',
          color: Colors.amber,
          lineWidth: 3,
        ),
      ],
      viewport: ViewportSpec(xMin: -6, xMax: 6, yMin: -6, yMax: 6),
    ),
    _ParametricExample(
      name: 'Log Spiral',
      series: [
        ParametricSeries(
          xExpression: '0.3*exp(0.15*t)*cos(t)',
          yExpression: '0.3*exp(0.15*t)*sin(t)',
          tMin: '0',
          tMax: '4 * pi',
          label: 'Log Spiral',
          color: Colors.pink,
          lineWidth: 2,
        ),
      ],
      viewport: ViewportSpec(xMin: -4, xMax: 4, yMin: -2, yMax: 2),
    ),
    _ParametricExample(
      name: 'Epicycloid',
      series: [
        ParametricSeries(
          xExpression: '4*cos(t) - cos(4*t)',
          yExpression: '4*sin(t) - sin(4*t)',
          tMin: '0',
          tMax: '2 * pi',
          label: 'Epicycloid',
          color: Colors.green,
          lineWidth: 2.5,
        ),
      ],
      viewport: ViewportSpec(xMin: -6, xMax: 6, yMin: -6, yMax: 6),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final example = _examples[_selectedExample];
    return DemoScaffold(
      title: 'Parametric Curves',
      controller: _controller,
      formula: 'x = f(t) , y = g(t)',
      description: 'Pick an example. t ranges over the value shown below.',
      controls: [
        SegmentedButton<int>(
          segments: _examples
              .asMap()
              .entries
              .map(
                (e) =>
                    ButtonSegment<int>(value: e.key, label: Text(e.value.name)),
              )
              .toList(),
          selected: {_selectedExample},
          onSelectionChanged: (s) => setState(() => _selectedExample = s.first),
        ),
        const SizedBox(height: 8),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('x(t) = ${example.series[0].xExpressions.first}'),
          subtitle: Text('y(t) = ${example.series[0].yExpressions.first}'),
        ),
      ],
      plot: Plot(
        spec: PlotSpec(series: example.series),
        viewport: example.viewport.copyWith(lockAspectRatio: true),
        controller: _controller,
      ),
    );
  }
}

class _ParametricExample {
  final String name;
  final List<ParametricSeries> series;
  final ViewportSpec viewport;
  const _ParametricExample({
    required this.name,
    required this.series,
    required this.viewport,
  });
}
