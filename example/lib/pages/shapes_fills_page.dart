import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Showcases the series types that do not have a dedicated page yet:
/// [PolygonSeries], [RaySeries], [ArcSeries], [BezierSeries] and
/// [FrequencyPolygonSeries], plus the public [PlotAreaFill] descriptor on [FunctionSeries].
class ShapesFillsPage extends StatefulWidget {
  /// Creates the shapes and fills demo.
  const ShapesFillsPage({super.key});

  @override
  State<ShapesFillsPage> createState() => _ShapesFillsPageState();
}

class _ShapesFillsPageState extends State<ShapesFillsPage> {
  final PlotController _controller = PlotController();
  int _tab = 0;

  /// Two cubic pieces. The points around the middle one are on one line, so the
  /// curve has no corner there.
  static const _wave = [
    PlotPoint.at(-2.3, -1.8),
    PlotPoint.at(-1.6, -0.8),
    PlotPoint.at(-0.7, -1.2),
    PlotPoint.at(0, -1.8),
    PlotPoint.at(0.7, -2.4),
    PlotPoint.at(1.6, -2.4),
    PlotPoint.at(2.3, -1.4),
  ];

  static const _titles = ['Geometry', 'Frequency polygon', 'Area fill'];
  static const _formulas = [
    r'polygon(vertices), ray(origin, direction), arc(center, radius, θ₁, θ₂), '
        r'bezier(points)',
    r'closed polyline through bin centres (xᵢ, fᵢ), closed down to baseline',
    r'FunctionSeries(expression, areaFill: PlotAreaFill(baseline, color, opacity))',
  ];
  static const _descriptions = [
    'Analytic geometry primitives draw true curves and clip infinite rays to the live viewport.',
    'A frequency polygon connects bin centres and closes to the baseline, like a histogram outline without bars.',
    'PlotAreaFill shades the region between a function and a baseline; here two fills overlap.',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ({PlotSpec spec, ViewportSpec viewport, PlotGrid grid}) _scene() {
    switch (_tab) {
      case 0:
        return (
          spec: PlotSpec(
            series: [
              PolygonSeries(
                vertices: [
                  for (var i = 0; i < 6; i++)
                    PlotPoint.at(
                      1.4 * math.cos(2 * math.pi * i / 6),
                      1.4 * math.sin(2 * math.pi * i / 6),
                    ),
                ],
                filled: true,
                label: 'hexagon',
                style: SeriesStyle(
                  color: const Color(0x5560A5FA),
                  fillColor: const Color(0x5560A5FA),
                  lineWidth: 2,
                ),
              ),
              RaySeries.fromDirection(
                origin: const PlotPoint.at(-0.6, -0.4),
                direction: const Offset(1, 0.7),
                label: 'ray',
                color: const Color(0xFFF43F5E),
                lineWidth: 2.5,
              ),
              RaySeries.fromDirection(
                origin: const PlotPoint.at(0.8, 0.9),
                direction: const Offset(-0.6, -1),
                label: 'ray 2',
                color: const Color(0xFFFDE047),
                lineWidth: 2.5,
              ),
              ArcSeries(
                center: PlotPoint.zero,
                radius: '2.0',
                startAngle: '0.2',
                endAngle: '2.6',
                label: 'arc',
                color: const Color(0xFF34D399),
                lineWidth: 3,
              ),
              ArcSeries(
                center: const PlotPoint.at(-0.8, 0.4),
                radius: '0.7',
                startAngle: 'pi',
                endAngle: '2*pi',
                label: 'clockwise arc',
                color: const Color(0xFFA78BFA),
                lineWidth: 2,
              ),
              BezierSeries(
                points: _wave,
                label: 'Bézier curve',
                color: const Color(0xFFF97316),
                lineWidth: 3,
              ),
              PolygonSeries(
                vertices: _wave,
                closed: false,
                label: 'its control points',
                color: const Color(0x99F97316),
                lineWidth: 1,
                dashPattern: const [4, 4],
              ),
            ],
          ),
          viewport: ViewportSpec.square(5),
          grid: CartesianGrid.majorOnly,
        );
      case 1:
        return (
          spec: PlotSpec(
            series: [
              FrequencyPolygonSeries(
                points: [
                  for (var i = 0; i < 12; i++)
                    FrequencyPolygonPoint(
                      x: i.toDouble(),
                      y: 14 * math.exp(-0.5 * math.pow((i - 4.5) / 2.2, 2)),
                    ),
                ],
                label: 'sample A',
                color: const Color(0xFF60A5FA),
                lineWidth: 2.5,
              ),
              FrequencyPolygonSeries(
                points: [
                  for (var i = 0; i < 12; i++)
                    FrequencyPolygonPoint(
                      x: i.toDouble(),
                      y: 10 * math.exp(-0.5 * math.pow((i - 7.0) / 1.6, 2)),
                    ),
                ],
                label: 'sample B',
                color: const Color(0xFFF472B6),
                lineWidth: 2.5,
              ),
            ],
          ),
          viewport: const ViewportSpec(xMin: -1, xMax: 12, yMin: -1, yMax: 17),
          grid: CartesianGrid.majorOnly,
        );
      default:
        return (
          spec: PlotSpec(
            series: [
              FunctionSeries(
                expression: 'sin(x)',
                xMin: '-pi',
                xMax: 'pi',
                label: 'sin(x)',
                color: const Color(0xFF60A5FA),
                areaFill: PlotAreaFill(
                  baseline: 0,
                  fillColor: const Color(0x5560A5FA),
                  fillOpacity: 0.45,
                ),
              ),
              FunctionSeries(
                expression: '0.5*cos(2*x)',
                xMin: '-pi',
                xMax: 'pi',
                label: '0.5 cos(2x)',
                color: const Color(0xFFF43F5E),
                areaFill: PlotAreaFill(baseline: -0.6, fillOpacity: 0.3),
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -3.4,
            xMax: 3.4,
            yMin: -1.4,
            yMax: 1.4,
          ),
          grid: CartesianGrid.majorOnly,
        );
    }
  }

  void _onTabChanged(int index) => setState(() => _tab = index);

  @override
  Widget build(BuildContext context) {
    final scene = _scene();
    final theme = Theme.of(context);
    return DemoScaffold(
      title: 'Shapes & Fills',
      formula: _formulas[_tab],
      description: _descriptions[_tab],
      controller: _controller,
      controls: [
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < _titles.length; i++)
              ChoiceChip(
                label: Text(_titles[i]),
                selected: _tab == i,
                onSelected: (_) => _onTabChanged(i),
              ),
          ],
        ),
      ],
      plot: Plot(
        spec: scene.spec,
        viewport: scene.viewport,
        grid: scene.grid,
        interaction: const PlotInteraction(
          enablePan: true,
          enableZoom: true,
          showZoomControls: true,
          showHelpButton: false,
        ),
        theme: PlotTheme.fromThemeData(theme),
        controller: _controller,
      ),
    );
  }
}
