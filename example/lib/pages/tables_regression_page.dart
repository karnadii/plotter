import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Explore tables, regression, dot plots and complex numbers.
class TablesRegressionPage extends StatefulWidget {
  /// Creates the page.
  const TablesRegressionPage({super.key});

  @override
  State<TablesRegressionPage> createState() => _TablesRegressionPageState();
}

class _TablesRegressionPageState extends State<TablesRegressionPage> {
  final PlotController _controller = PlotController();
  int _tab = 0;

  static const _titles = [
    'Dot Plot',
    'Regression',
    'Table',
    'Complex Plane',
    'Geometry',
    'Fill & Domain',
  ];

  static const _samples = [
    [
      0.2,
      0.3,
      0.3,
      0.4,
      0.5,
      0.5,
      0.5,
      0.6,
      0.6,
      0.7,
      0.8,
      0.8,
      0.9,
      1.1,
      1.2,
      1.2,
      1.4,
      1.5,
      1.7,
      0.4,
      0.6,
      0.8,
      1.0,
      1.3,
    ],
  ];

  static const _regressionData = [
    Offset(0, 0.4),
    Offset(1, 2.1),
    Offset(2, 3.8),
    Offset(3, 6.2),
    Offset(4, 7.9),
    Offset(5, 10.3),
    Offset(6, 12.1),
    Offset(7, 14.4),
  ];

  ({PlotSpec spec, ViewportSpec viewport, String formula, String description})
  _scene() {
    switch (_tab) {
      case 0:
        return (
          spec: PlotSpec(
            series: [
              DotPlotSeries.fromValues(
                _samples.first,
                min: 0,
                max: 2,
                binCount: 20,
                style: const SeriesStyle(color: Color(0xFF34D399)),
                label: 'samples',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -0.2,
            xMax: 2.2,
            yMin: -0.5,
            yMax: 4,
          ),
          formula: 'stacked dots · binCount = 20',
          description:
              'A first-class dot plot. Repeated values stack into columns '
              'above the x axis.',
        );
      case 1:
        return (
          spec: PlotSpec(
            series: [
              RegressionSeries(
                data: _regressionData,
                model: RegressionModel.linear,
                showResiduals: true,
                color: const Color(0xFFF472B6),
                lineWidth: 2.5,
                label: 'least squares',
              ),
              DataSeries(
                data: _regressionData,
                showPoints: true,
                showLines: false,
                color: const Color(0xFF60A5FA),
                style: const SeriesStyle(pointRadius: 4),
                label: 'observations',
              ),
            ],
          ),
          viewport: const ViewportSpec(xMin: -1, xMax: 8, yMin: -1, yMax: 16),
          formula: 'y ≈ a·x + b · residuals shown',
          description:
              'Least-squares fit over explicit data with residual segments '
              'from each observation to the fitted line.',
        );
      case 2:
        return (
          spec: PlotSpec(
            series: [
              TableSeries(
                columns: [
                  const TableColumn.values('literal', [
                    1,
                    3,
                    2,
                    5,
                    4,
                  ], showLines: true),
                  const TableColumn.expression(
                    'doubled + 1',
                    '2*x + 1',
                    showPoints: false,
                    color: Color(0xFFF472B6),
                  ),
                ],
                showPoints: true,
                showLines: true,
                style: const SeriesStyle(
                  listColors: [Color(0xFF38BDF8), Color(0xFFFBBF24)],
                  lineWidth: 2,
                ),
                label: 'table',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -0.5,
            xMax: 4.5,
            yMin: -1,
            yMax: 12,
          ),
          formula: 'literal column + computed expression column',
          description:
              'Computed columns are evaluated by the parser once per row '
              'with x bound to the zero-based row index.',
        );
      case 3:
        return (
          spec: PlotSpec(
            series: [
              ComplexPointSeries.family(
                realExpressions: const ['1', '0', '-1', '0'],
                imaginaryExpressions: const ['0', '1', '0', '-1'],
                style: const SeriesStyle(
                  color: Color(0xFFA78BFA),
                  pointShape: PointShape.circle,
                  pointRadius: 7,
                ),
                label: 'roots of unity',
              ),
              CircleSeries(
                center: PlotPoint.zero,
                radius: '1',
                style: const SeriesStyle(
                  color: Color(0x554CC9F0),
                  lineWidth: 1,
                  dashPattern: [4, 4],
                ),
                label: 'unit circle',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -1.5,
            xMax: 1.5,
            yMin: -1.5,
            yMax: 1.5,
            lockAspectRatio: true,
          ),
          formula: 'z = re + im·i  →  (re, im)',
          description:
              'Complex values plotted on the (re, im) plane using the '
              'standard point styling.',
        );
      case 4:
        return (
          spec: PlotSpec(
            series: [
              PolygonSeries.regular(
                center: PlotPoint.zero,
                radius: '1.4',
                sides: 6,
                style: const SeriesStyle(
                  color: Color(0xFFFDE047),
                  lineWidth: 2,
                ),
                label: 'hexagon',
              ),
              CircleSeries(
                center: PlotPoint.zero,
                radius: '0.5',
                style: const SeriesStyle(
                  color: Color(0xFF34D399),
                  lineWidth: 2,
                ),
                label: 'circle',
              ),
              EllipseSeries(
                center: const PlotPoint.at(-1.1, 1.1),
                radiusX: '0.5',
                radiusY: '0.3',
                style: const SeriesStyle(
                  color: Color(0xFFA78BFA),
                  lineWidth: 2,
                ),
                label: 'ellipse',
              ),
              RectangleSeries(
                center: const PlotPoint.at(1.4, -1.1),
                width: '0.9',
                height: '0.6',
                filled: true,
                style: const SeriesStyle(
                  color: Color(0xFFF472B6),
                  fillColor: Color(0x55F472B6),
                ),
                label: 'rectangle',
              ),
              RaySeries.fromDirection(
                origin: PlotPoint.zero,
                direction: const Offset(1, 0.6),
                style: const SeriesStyle(
                  color: Color(0xFFF97316),
                  lineWidth: 3,
                  arrows: ArrowDirection.positive,
                ),
                label: 'ray (arrow)',
              ),
              SegmentSeries(
                start: const PlotPoint.at(-1.4, -0.8),
                end: const PlotPoint.at(-1.4, 0.8),
                style: const SeriesStyle(
                  color: Color(0xFF60A5FA),
                  lineWidth: 3,
                  arrows: ArrowDirection.both,
                ),
                label: 'segment (arrows)',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -2,
            xMax: 2.5,
            yMin: -2,
            yMax: 2,
            lockAspectRatio: true,
          ),
          formula:
              'regularPolygon · circle · ellipse · rectangle · ray · segment',
          description:
              'Analytic geometry with configurable arrowheads '
              '(none / positive / both), plus axis-aligned ellipse and '
              'rectangle primitives.',
        );
      default:
        return (
          spec: PlotSpec(
            series: [
              ImplicitSeries(
                expression: 'y <= 0.6*sin(2*x) + 0.2',
                style: const SeriesStyle(
                  color: Color(0xFFF472B6),
                  fillColor: Color(0xFF7C3AED),
                  fillOpacity: 0.35,
                  lineWidth: 2,
                ),
                label: 'shaded region',
              ),
              FunctionSeries(
                expression: 'cos(x)',
                xMin: '-4',
                xMax: '4',
                domainPredicate: 'x > 0',
                color: const Color(0xFF22D3EE),
                lineWidth: 3,
                label: 'x > 0 only',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -4,
            xMax: 4,
            yMin: -2,
            yMax: 2,
            lockAspectRatio: true,
          ),
          formula: 'fillColor / fillOpacity · domainPredicate: x > 0',
          description:
              'Inequality regions use configurable fill styling, and the '
              'cosine curve is clipped by a comparison-syntax predicate.',
        );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene();
    return DemoScaffold(
      title: 'Tables & Regression',
      controller: _controller,
      formula: scene.formula,
      description: scene.description,
      controls: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var i = 0; i < _titles.length; i++)
              ChoiceChip(
                label: Text(_titles[i]),
                selected: _tab == i,
                onSelected: (_) => setState(() => _tab = i),
              ),
          ],
        ),
      ],
      plot: Plot(
        spec: scene.spec,
        viewport: scene.viewport,
        controller: _controller,
      ),
    );
  }
}
