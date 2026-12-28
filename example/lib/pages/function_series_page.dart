import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class FunctionSeriesPage extends StatefulWidget {
  const FunctionSeriesPage({super.key});

  @override
  State<FunctionSeriesPage> createState() => _FunctionSeriesPageState();
}

class _FunctionSeriesPageState extends State<FunctionSeriesPage> {
  static const _examples = [
    'x^2; sin(x); cos(x)',
    '{x < 0: x; x >= 0: x^2}',
    'sin(x); cos(x); tan(x)',
    'log(x); exp(x); sqrt(x)',
    'log(2, 8); log(10, 1000)',
    'abs(x); sin(x) / x',
  ];

  String _expression = '{x < 0: x; x >= 0: x^2}';
  late final TextEditingController _editor;
  final PlotController _controller = PlotController();

  @override
  void initState() {
    super.initState();
    _editor = TextEditingController(text: _expression);
  }

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  List<PlotSeries> _buildSeries() {
    final expressions = <String>[];
    var braceDepth = 0;
    var lastSplit = 0;
    for (var i = 0; i < _expression.length; i++) {
      final c = _expression[i];
      if (c == '{') {
        braceDepth++;
      } else if (c == '}') {
        braceDepth--;
      } else if (c == ';' && braceDepth == 0) {
        expressions.add(_expression.substring(lastSplit, i));
        lastSplit = i + 1;
      }
    }
    expressions.add(_expression.substring(lastSplit));
    return expressions
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map((e) => FunctionSeries(expression: e, label: e))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final series = _buildSeries();
    return DemoScaffold(
      title: 'Function Series',
      controller: _controller,
      formula: 'y = f(x)',
      description:
          'Type one or more `;`-separated expressions. Use x as the variable. '
          'Try `log(...)`, `exp(...)`, piecewise `{cond: expr; default}`.',
      controls: [
        TextField(
          controller: _editor,
          decoration: const InputDecoration(
            labelText: 'Expression',
            hintText: 'e.g. sin(x), cos(x)',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => setState(() => _expression = v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: _examples
              .map(
                (ex) => FilterChip(
                  label: Text(ex),
                  selected: _expression == ex,
                  onSelected: (_) {
                    _editor.text = ex;
                    setState(() => _expression = ex);
                  },
                ),
              )
              .toList(),
        ),
      ],
      plot: Plot(
        spec: PlotSpec(series: series),
        viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        grid: const CartesianGrid(showMinor: true),
        xAxis: const AxisStyle(title: 'x'),
        yAxis: const AxisStyle(title: 'y'),
        controller: _controller,
      ),
    );
  }
}
