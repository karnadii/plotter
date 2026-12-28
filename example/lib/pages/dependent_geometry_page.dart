import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// A GeoGebra-style construction: three draggable points A, B, C and figures
/// that are *defined from them*, not redrawn by the host. Each figure is a
/// geometry series whose points and radius are expressions of the parameters
/// (`PlotPoint('ax', 'ay')`, `radius: 'sqrt((bx-ax)^2 + (by-ay)^2)'`), so
/// dragging a point updates the triangle, the circle, the angle and the line
/// together.
class DependentGeometryPage extends StatefulWidget {
  /// Creates the page.
  const DependentGeometryPage({super.key});

  @override
  State<DependentGeometryPage> createState() => _DependentGeometryPageState();
}

class _DependentGeometryPageState extends State<DependentGeometryPage> {
  final PlotController _controller = PlotController();

  // A = (ax, ay), B = (bx, by), C = (cx, cy) — avoid 'e' (Euler's constant).
  PlotParameters _parameters = const PlotParameters({
    'ax': -3.0,
    'ay': -1.0,
    'bx': 3.0,
    'by': -1.0,
    'cx': 0.0,
    'cy': 3.0,
  });

  @override
  void initState() {
    super.initState();
    // `signals` is valid before the plot exists, so subscribe right away. The
    // dragged values only move the figures once they are fed back below.
    _controller.signals.parameters.addListener(_onParameters);
  }

  @override
  void dispose() {
    _controller.signals.parameters.removeListener(_onParameters);
    _controller.dispose();
    super.dispose();
  }

  void _onParameters() => setState(() => _parameters = _controller.parameters);

  double _p(String name) => _parameters[name] ?? 0;

  double get _ab => math.sqrt(
    math.pow(_p('bx') - _p('ax'), 2) + math.pow(_p('by') - _p('ay'), 2),
  );

  /// The interior angle at B, in degrees.
  double get _angleAtB {
    final ux = _p('ax') - _p('bx'), uy = _p('ay') - _p('by');
    final vx = _p('cx') - _p('bx'), vy = _p('cy') - _p('by');
    final denom = math.sqrt(ux * ux + uy * uy) * math.sqrt(vx * vx + vy * vy);
    if (denom == 0) return double.nan;
    return math.acos(((ux * vx + uy * vy) / denom).clamp(-1.0, 1.0)) *
        180 /
        math.pi;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mono = TextStyle(fontFamily: 'monospace', color: cs.onSurfaceVariant);
    return DemoScaffold(
      title: 'Dependent Geometry',
      controller: _controller,
      formula: "SegmentSeries(start: PlotPoint('ax', 'ay'), end: PlotPoint('bx', 'by'))",
      description:
          'Drag A, B or C. The triangle, the circle (centre A through B), the '
          'angle at B and the line AC are series defined from the points\' '
          'parameters, so they follow with no redraw code.',
      controls: [
        Text('Measurements', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Text(
          'A = (${_p('ax').toStringAsFixed(2)}, ${_p('ay').toStringAsFixed(2)})',
          style: mono,
        ),
        Text(
          'B = (${_p('bx').toStringAsFixed(2)}, ${_p('by').toStringAsFixed(2)})',
          style: mono,
        ),
        Text(
          'C = (${_p('cx').toStringAsFixed(2)}, ${_p('cy').toStringAsFixed(2)})',
          style: mono,
        ),
        const SizedBox(height: 8),
        Text('|AB| = ${_ab.toStringAsFixed(2)}', style: mono),
        Text(
          '∠B = ${_angleAtB.isNaN ? '—' : '${_angleAtB.toStringAsFixed(1)}°'}',
          style: mono,
        ),
      ],
      plot: Plot(
        spec: PlotSpec(
          series: [
            PolygonSeries(
              id: 'triangle',
              vertices: [
                PlotPoint('ax', 'ay'),
                PlotPoint('bx', 'by'),
                PlotPoint('cx', 'cy'),
              ],
              filled: true,
              label: 'triangle ABC',
              style: SeriesStyle(
                color: cs.primary,
                fillColor: cs.primary.withValues(alpha: 0.14),
                lineWidth: 2,
              ),
            ),
            CircleSeries(
              id: 'circle',
              center: PlotPoint('ax', 'ay'),
              radius: 'sqrt((bx-ax)^2 + (by-ay)^2)',
              label: 'circle (A, |AB|)',
              style: SeriesStyle(
                color: cs.tertiary,
                lineWidth: 1.5,
                dashPattern: const [6, 4],
              ),
            ),
            AngleSeries(
              id: 'angle',
              point1: PlotPoint('ax', 'ay'),
              vertex: PlotPoint('bx', 'by'),
              point2: PlotPoint('cx', 'cy'),
              radius: '0.8',
              showArms: false,
              label: 'angle B',
              style: SeriesStyle(color: cs.error, lineWidth: 2),
            ),
            LineSeries(
              id: 'line',
              point1: PlotPoint('ax', 'ay'),
              point2: PlotPoint('cx', 'cy'),
              label: 'line AC',
              style: SeriesStyle(
                color: cs.secondary,
                lineWidth: 1,
                dashPattern: const [2, 4],
              ),
            ),
          ],
        ),
        viewport: const ViewportSpec(
          xMin: -8,
          xMax: 8,
          yMin: -6,
          yMax: 6,
          lockAspectRatio: true,
        ),
        parameters: _parameters,
        draggablePoints: [
          DraggablePoint(
            xParam: 'ax',
            yParam: 'ay',
            label: 'A',
            color: cs.primary,
            radius: 12,
          ),
          DraggablePoint(
            xParam: 'bx',
            yParam: 'by',
            label: 'B',
            color: cs.primary,
            radius: 12,
          ),
          DraggablePoint(
            xParam: 'cx',
            yParam: 'cy',
            label: 'C',
            color: cs.primary,
            radius: 12,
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
