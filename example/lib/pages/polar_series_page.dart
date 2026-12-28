import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class PolarSeriesPage extends StatefulWidget {
  const PolarSeriesPage({super.key});

  @override
  State<PolarSeriesPage> createState() => _PolarSeriesPageState();
}

class _PolarSeriesPageState extends State<PolarSeriesPage> {
  int _selectedExample = 0;
  final PlotController _controller = PlotController();

  static final _examples = [
    _PolarExample(
      name: 'Cardioid',
      series: [
        PolarSeries(
          rExpression: '2.5*(1-cos(theta))',
          label: 'Cardioid',
          color: Colors.red,
        ),
      ],
      viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
    ),
    _PolarExample(
      name: '8-Petal Rose',
      series: [
        PolarSeries(
          rExpression: '4*cos(4*theta)',
          label: 'Rose (8 petals)',
          color: Colors.indigo,
        ),
      ],
      viewport: const ViewportSpec(xMin: -6, xMax: 6, yMin: -6, yMax: 6),
    ),
    _PolarExample(
      name: 'Spiral of Archimedes',
      series: [
        PolarSeries(
          rExpression: 'theta',
          thetaMax: '4 * pi',
          label: 'Spiral of Archimedes',
          color: Colors.teal,
        ),
      ],
      viewport: const ViewportSpec(xMin: -14, xMax: 14, yMin: -14, yMax: 14),
    ),
    _PolarExample(
      name: 'Limacon',
      series: [
        PolarSeries(
          rExpression: '2 + 3*cos(theta)',
          label: 'Limacon',
          color: Colors.orange,
        ),
      ],
      viewport: const ViewportSpec(xMin: -8, xMax: 8, yMin: -6, yMax: 6),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final example = _examples[_selectedExample];
    final theta = example.series[0];
    return DemoScaffold(
      title: 'Polar Curves',
      controller: _controller,
      formula: 'r = f(θ)',
      description: 'Pick an example. The grid is polar.',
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
          title: Text('r = ${theta.rExpressions?.first ?? ''}'),
          subtitle: Text('θ ∈ [${theta.thetaMin}, ${theta.thetaMax}]'),
        ),
      ],
      plot: Plot(
        spec: PlotSpec(series: example.series),
        viewport: example.viewport.copyWith(lockAspectRatio: true),
        grid: const PolarGrid(),
        controller: _controller,
      ),
    );
  }
}

class _PolarExample {
  final String name;
  final List<PolarSeries> series;
  final ViewportSpec viewport;
  const _PolarExample({
    required this.name,
    required this.series,
    required this.viewport,
  });
}
