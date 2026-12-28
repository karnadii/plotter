import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Adds a `saw(formula)` call and leaves everything else to [MathParser].
final class SawParser extends ExpressionParser {
  final MathParser _formulas = MathParser();
  static final RegExp _saw = RegExp(r'^saw\((.+)\)$');

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) {
    final inside = _saw.firstMatch(expression.trim())?[1];
    if (inside == null) return _formulas.evaluate(expression, x, parameters);
    final v = evaluate(inside, x, parameters);
    return 2 * (v - v.floorToDouble()) - 1; // From -1 to 1.
  }
}

/// Demonstrates injecting a host-defined grammar through a parser.
class CustomParserPage extends StatefulWidget {
  /// Creates the showcase.
  const CustomParserPage({super.key});

  @override
  State<CustomParserPage> createState() => _CustomParserPageState();
}

class _CustomParserPageState extends State<CustomParserPage> {
  final PlotController _controller = PlotController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sampler = SyncExpressionSampler(parser: SawParser());
    return DemoScaffold(
      controller: _controller,
      title: 'Custom Parser',
      formula: r'FunctionSeries("saw(x/2)") → sawtooth',
      description:
          'SawParser adds saw(expr) and delegates every other expression to '
          'MathParser. Injected via SyncExpressionSampler(parser:) '
          '— no engine changes.',
      plot: Plot(
        spec: PlotSpec(
          series: [
            FunctionSeries(
              expression: 'saw(x/2)',
              color: Colors.deepPurple,
              label: 'saw(x/2)',
            ),
          ],
        ),
        viewport: const ViewportSpec(xMin: -8, xMax: 8, yMin: -1.4, yMax: 1.4),
        sampler: sampler,
      ),
    );
  }
}
