import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Interactive calculus-and-constructions showcase for the example app.
class CalculusConstructionsPage extends StatefulWidget {
  /// Creates the showcase page.
  const CalculusConstructionsPage({super.key});

  @override
  State<CalculusConstructionsPage> createState() =>
      _CalculusConstructionsPageState();
}

class _CalculusConstructionsPageState extends State<CalculusConstructionsPage> {
  final PlotController _controller = PlotController();
  int _tab = 0;
  double _a = 1.0;

  static const _tabs = [
    'Derivatives',
    'Area between',
    'Construction',
    'ODE field',
    'Riemann',
    'List family',
    'Intersections',
  ];

  ({PlotSpec spec, ViewportSpec viewport, String formula, String description})
  _scene() {
    final a = _a.toStringAsFixed(1);
    switch (_tab) {
      case 0:
        return (
          spec: PlotSpec(
            series: [
              FunctionSeries(
                expression: 'a*sin(x)',
                color: const Color(0xFF60A5FA),
                lineWidth: 3,
                label: 'f = a·sin(x)',
              ),
              FunctionSeries(
                expression: 'deriv(a*sin(x), x)',
                color: const Color(0xFFF472B6),
                lineWidth: 2,
                label: "f' (numeric)",
              ),
              FunctionSeries(
                expression: 'integral(a*x, x, 0, 1)',
                color: const Color(0xFF34D399),
                lineWidth: 2,
                label: '∫a·x dx (0→1)',
              ),
            ],
          ),
          viewport: const ViewportSpec(xMin: -6, xMax: 6, yMin: -3, yMax: 3),
          formula:
              'f(x) = $a·sin(x)   ·   f′(x) via deriv()   ·   ∫a·x dx via integral()',
          description:
              'Named functions plus numeric derivative / definite integral '
              'evaluated inside expressions. Move the a slider to watch the '
              'curve and its derivative change together.',
        );
      case 1:
        return (
          spec: PlotSpec(
            series: [
              RegionBetweenSeries(
                upperExpression: 'a*cos(x)',
                lowerExpression: '0.4*x',
                xMin: '-3',
                xMax: '3',
                color: const Color(0xFFA78BFA),
                label: 'shaded band',
              ),
              FunctionSeries(
                expression: 'a*cos(x)',
                color: const Color(0xFF22D3EE),
                lineWidth: 2,
                label: 'upper',
              ),
              FunctionSeries(
                expression: '0.4*x',
                color: const Color(0xFFFBBF24),
                lineWidth: 2,
                label: 'lower',
              ),
            ],
          ),
          viewport: const ViewportSpec(xMin: -4, xMax: 4, yMin: -3, yMax: 3),
          formula: '∫ from -3 to 3 of [a·cos(x) − 0.4x] dx   (a = $a)',
          description:
              'RegionBetweenSeries fills the band between two functions with '
              'a single first-class series, including legend and styling.',
        );
      case 2:
        final vertex = Offset(0, 0);
        final left = Offset(-_a * 1.6, 0.8);
        final right = Offset(_a * 1.2, 1.9);
        return (
          spec: PlotSpec(
            series: [
              CircleSeries(
                center: PlotPoint.fromOffset(vertex),
                radius: '$_a',
                color: const Color(0xFF60A5FA),
                label: 'circle r = $a',
              ),
              AngleSeries(
                point1: PlotPoint.fromOffset(left),
                vertex: PlotPoint.fromOffset(vertex),
                point2: PlotPoint.fromOffset(right),
                radius: '0.6',
                color: const Color(0xFFF472B6),
                label: 'angle at origin',
              ),
              SegmentSeries(
                start: PlotPoint.fromOffset(left),
                end: PlotPoint.fromOffset(right),
                color: const Color(0xFF34D399),
                label: 'chord',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -4,
            xMax: 4,
            yMin: -4,
            yMax: 4,
            lockAspectRatio: true,
          ),
          formula: 'circle(O, $a) · ∠(A,O,B) · chord AB',
          description:
              'Analytical geometry primitives render as true canvas curves '
              'and stay sharp at any zoom. The slider resizes the circle and '
              'moves the construction points.',
        );
      case 3:
        return (
          spec: PlotSpec(
            series: [
              SlopeFieldSeries(
                expression: 'x - a*y',
                color: const Color(0xFF64748B),
                label: "y' = x − a·y",
              ),
              FunctionSeries(
                expression: 'x/a + 1',
                color: const Color(0xFFF472B6),
                lineWidth: 3,
                label: 'sample solution',
              ),
            ],
          ),
          viewport: const ViewportSpec(xMin: -4, xMax: 4, yMin: -4, yMax: 4),
          formula: "y' = x − $a·y   ·   trajectory y = x/$a + 1",
          description:
              'A slope field evaluates its direction expression on a grid. '
              'Change a to rotate the field away from the sample trajectory.',
        );
      case 4:
        // Riemann sum of a·sin(x) over [-π, π] rendered as boxes whose
        // widths are the partition and heights the sampled function value.
        const partitions = 12;
        final rectangles = PlotMath.riemannRectangles(
          (x) => _a * math.sin(x),
          -math.pi,
          math.pi,
          partitions,
          RiemannMethod.midpoint,
        );
        final sum = PlotMath.riemannSum(
          (x) => _a * math.sin(x),
          -math.pi,
          math.pi,
          partitions,
          RiemannMethod.midpoint,
        );
        return (
          spec: PlotSpec(
            series: [
              FunctionSeries(
                expression: 'a*sin(x)',
                color: const Color(0xFF22D3EE),
                lineWidth: 2,
                label: 'f = a·sin(x)',
              ),
              BarChartSeries(
                bars: [
                  for (final r in rectangles)
                    BarChartItem(position: r.sampleX, length: r.height),
                ],
                barWidth: 1.0,
                color: const Color(0x66818CF8),
                label: 'midpoint boxes · n=$partitions',
              ),
            ],
          ),
          viewport: const ViewportSpec(xMin: -4, xMax: 4, yMin: -4, yMax: 4),
          formula:
              'Riemann midpoint Σ = ${sum.toStringAsFixed(4)} '
              '(a = $a, n = $partitions)',
          description:
              'The Riemann kernel partitions [-π, π] into boxes; the slider '
              'scales the function and therefore every box height and the '
              'summed area. Switch methods in code to compare left / right / '
              'midpoint / trapezoidal rules.',
        );
      case 5:
        // Desmos-style list comprehension expands into one function series
        // per generated expression — a curve family from a single source.
        final family = ExpressionParser.expandListComprehension(
          '[k*x for k=1..5]',
        );
        final palette = [
          const Color(0xFF60A5FA),
          const Color(0xFFF472B6),
          const Color(0xFF34D399),
          const Color(0xFFFBBF24),
          const Color(0xFFA78BFA),
        ];
        return (
          spec: PlotSpec(
            series: [
              for (var i = 0; i < family.length; i++)
                FunctionSeries(
                  expression: family[i],
                  color: palette[i % palette.length],
                  lineWidth: 2,
                  label: 'y = ${family[i]}',
                ),
            ],
          ),
          viewport: const ViewportSpec(xMin: -4, xMax: 4, yMin: -4, yMax: 4),
          formula:
              'list comprehension: [k*x for k=1..5] → '
              '${family.join(', ')}',
          description:
              'A single Desmos-style list comprehension expands into five '
              'pre-expressed curves. The parameter slider is intentionally '
              'unused here: the family is generated at construction time.',
        );
      case 6:
        // Analytic line/circle intersections computed by the geometry kernel
        // and displayed as a first-class data series.
        final radius = _a * 1.5;
        final hits = PlotGeometry.intersectLineCircle(
          (const Offset(-4, 0), const Offset(4, 0)),
          (center: Offset.zero, radius: radius),
        );
        final p1 = const Offset(-4, 0);
        final p2 = const Offset(4, 0);
        return (
          spec: PlotSpec(
            series: [
              CircleSeries(
                center: PlotPoint.zero,
                radius: '$radius',
                color: const Color(0xFF60A5FA),
                label: 'circle O, r = ${radius.toStringAsFixed(2)}',
              ),
              LineSeries(
                point1: PlotPoint.fromOffset(p1),
                point2: PlotPoint.fromOffset(p2),
                color: const Color(0xFF94A3B8),
                label: 'y = 0',
              ),
              DataSeries(
                data: hits,
                color: const Color(0xFFF472B6),
                showPoints: true,
                label: 'analytic intersections',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -5,
            xMax: 5,
            yMin: -5,
            yMax: 5,
            lockAspectRatio: true,
          ),
          formula:
              'line y=0 ∩ circle(O, ${radius.toStringAsFixed(2)}) → '
              '${hits.map((p) => '(${p.dx.toStringAsFixed(3)}, ${p.dy.toStringAsFixed(3)})').join(', ')}',
          description:
              'Intersections come from the analytical geometry kernel '
              '(1e-12 tolerance), not from pixel interpolation. Growing the '
              'slider moves the two intersection points along the line.',
        );
      default:
        return (
          spec: const PlotSpec(series: []),
          viewport: const ViewportSpec(),
          formula: '',
          description: '',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene();
    return DemoScaffold(
      title: 'Calculus & Constructions',
      controller: _controller,
      formula: scene.formula,
      description: scene.description,
      controls: [
        const Text(
          'A11y: series kinds are spoken; [ and ] cycle points of interest.',
          key: ValueKey('a11y-hint'),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              ChoiceChip(
                label: Text(_tabs[i]),
                selected: _tab == i,
                onSelected: (_) => setState(() => _tab = i),
              ),
          ],
        ),
        Row(
          children: [
            const Text('parameter a'),
            Expanded(
              child: Slider(
                key: const ValueKey('parameter-a-slider'),
                value: _a,
                min: 0.5,
                max: 3,
                divisions: 5,
                label: _a.toStringAsFixed(1),
                onChanged: (value) => setState(() => _a = value),
              ),
            ),
            Text(
              _a.toStringAsFixed(1),
              key: const ValueKey('parameter-a-value'),
            ),
          ],
        ),
      ],
      plot: Plot(
        spec: scene.spec,
        viewport: scene.viewport,
        parameters: PlotParameters({'a': _a}),
        controller: _controller,
      ),
    );
  }
}
