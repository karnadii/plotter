import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class ImplicitInteractivePage extends StatefulWidget {
  const ImplicitInteractivePage({super.key});

  @override
  State<ImplicitInteractivePage> createState() =>
      _ImplicitInteractivePageState();
}

class _ImplicitInteractivePageState extends State<ImplicitInteractivePage> {
  final PlotController _controller = PlotController();

  PlotParameters _parameters = const PlotParameters({'a': 3.0, 'b': 2.0});

  String _expression = 'x^2 + y^2 = a^2 + b^2';

  @override
  void initState() {
    super.initState();
    // `signals` is valid before the plot exists, so subscribe right away.
    _controller.signals.parameters.addListener(_onParametersChanged);
  }

  @override
  void dispose() {
    _controller.signals.parameters.removeListener(_onParametersChanged);
    super.dispose();
  }

  void _onParametersChanged() {
    setState(() => _parameters = _controller.parameters);
  }

  static const _examples = [
    _ImplicitExample(
      name: 'Circle (Implicit)',
      expr: 'x^2 + y^2 = a^2 + b^2',
      desc: 'Drag the anchor point to resize the circle.',
    ),
    _ImplicitExample(
      name: 'Hyperbola (Implicit)',
      expr: 'x^2 - y^2 = a^2 - b^2',
      desc: 'Drag the anchor to morph the hyperbola shape.',
    ),
    _ImplicitExample(
      name: 'Sine Shading (Inequality)',
      expr: 'y <= sin(x) + (b - sin(a))',
      desc:
          'Shades the region below the sine wave. Drag the anchor to '
          'shift vertically and horizontally.',
    ),
    _ImplicitExample(
      name: 'Wave Inequality',
      expr: 'y >= b * cos(x - a)',
      desc:
          'Shades region above the wave. Drag horizontally for phase '
          'shift, vertically for amplitude.',
    ),
  ];

  PlotParameters _paramsFor(String expression) {
    if (expression.contains('x^2 + y^2')) {
      return const PlotParameters({'a': 3.0, 'b': 4.0});
    } else if (expression.contains('x^2 - y^2')) {
      return const PlotParameters({'a': 4.0, 'b': 2.0});
    } else if (expression.contains('sin(x)')) {
      return const PlotParameters({'a': 0.0, 'b': 2.0});
    } else if (expression.contains('cos(x')) {
      return const PlotParameters({'a': 0.0, 'b': 3.0});
    }
    return _parameters;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return DemoScaffold(
      title: 'Implicit & Interactive',
      controller: _controller,
      formula: _expression,
      description: 'Drag the anchor point on the plot to change "a" and "b".',
      controls: [
        Text('Examples', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        ..._examples.map(
          (ex) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() {
                _expression = ex.expr;
                _parameters = _paramsFor(ex.expr);
              }),
              child: _ExampleTile(
                example: ex,
                selected: _expression == ex.expr,
              ),
            ),
          ),
        ),
        const Divider(height: 24),
        Text(
          'Active Parameter Values',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'a = ${_parameters['a']?.toStringAsFixed(2)}',
          style: TextStyle(fontFamily: 'monospace', color: cs.onSurfaceVariant),
        ),
        Text(
          'b = ${_parameters['b']?.toStringAsFixed(2)}',
          style: TextStyle(fontFamily: 'monospace', color: cs.onSurfaceVariant),
        ),
      ],
      plot: Plot(
        interaction: const PlotInteraction(deferSeriesUpdateDuringPan: true),
        spec: PlotSpec(
          series: [
            ImplicitSeries(
              expression: _expression,
              color: cs.primary,
              lineWidth: 3.0,
            ),
          ],
        ),
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: true,
        ),
        parameters: _parameters,
        draggablePoints: [
          DraggablePoint(
            xParam: 'a',
            yParam: 'b',
            color: cs.secondary,
            radius: 12.0,
          ),
        ],
        grid: const CartesianGrid(showMinor: true),
        xAxis: const AxisStyle(title: 'x'),
        yAxis: const AxisStyle(title: 'y'),
        controller: _controller,
      ),
    );
  }
}

class _ImplicitExample {
  final String name;
  final String expr;
  final String desc;
  const _ImplicitExample({
    required this.name,
    required this.expr,
    required this.desc,
  });
}

class _ExampleTile extends StatelessWidget {
  final _ImplicitExample example;
  final bool selected;
  const _ExampleTile({required this.example, required this.selected});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(
          color: selected ? cs.primary : cs.outlineVariant,
          width: selected ? 2.0 : 1.0,
        ),
        borderRadius: BorderRadius.circular(8),
        color: selected ? cs.primaryContainer.withValues(alpha: 0.1) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            example.name,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: selected ? cs.primary : null,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Equation: ${example.expr}',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(example.desc, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
