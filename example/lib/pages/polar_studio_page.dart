import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Explore polar angle units,
/// angle-label density and draggable-point grid capture.
class PolarStudioPage extends StatefulWidget {
  /// Creates the polar studio showcase.
  const PolarStudioPage({super.key});

  @override
  State<PolarStudioPage> createState() => _PolarStudioPageState();
}

class _PolarStudioPageState extends State<PolarStudioPage> {
  final PlotController _controller = PlotController();

  AngleUnit _unit = AngleUnit.radians;
  double _labelStep = 30;
  bool _stickyEdgeLabels = false;
  DragSnapMode _capturing = DragSnapMode.off;
  PlotParameters _parameters = const PlotParameters({'px': 4.0, 'py': 0.0});

  @override
  void initState() {
    super.initState();
    // `signals` is valid before the plot exists, so subscribe right away.
    _controller.signals.parameters.addListener(_onParametersChanged);
  }

  @override
  void dispose() {
    _controller.signals.parameters.removeListener(_onParametersChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onParametersChanged() {
    setState(() => _parameters = _controller.parameters);
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
  );

  @override
  Widget build(BuildContext context) {
    final px = _parameters['px'] ?? 0;
    final py = _parameters['py'] ?? 0;
    final r = math.sqrt(px * px + py * py);
    final rawPhi = r > 0 ? math.atan2(py, px) : 0.0;
    final normPhi = rawPhi < -1e-12
        ? rawPhi + 2 * math.pi
        : (rawPhi.abs() < 1e-12 ? 0.0 : rawPhi);
    final angleText = switch (_unit) {
      AngleUnit.radians =>
        PlotNumberFormatter.formatPi(normPhi, math.pi / 12) ??
            '${normPhi.toStringAsFixed(2)} rad',
      AngleUnit.degrees => '${(normPhi * 180 / math.pi).toStringAsFixed(1)}°',
      AngleUnit.degreesMinutesSeconds => PlotNumberFormatter.formatDms(
        normPhi * 180 / math.pi,
      ),
    };

    return DemoScaffold(
      title: 'Polar Studio',
      controller: _controller,
      formula: 'r = R·cos(4(θ − φ))',
      description:
          'Switch angle units (rad/deg/DMS), choose how often angle labels '
          'appear, and drag the petal-tip handle P with polar grid-capture '
          'modes. The readout shows live polar coordinates (R, φ).',
      controls: [
        Text('Angle unit', style: Theme.of(context).textTheme.labelLarge),
        Tooltip(
          message: 'Angle unit for tick and polar labels',
          child: Wrap(
            spacing: 6,
            children: [
              _chip(
                'Rad',
                _unit == AngleUnit.radians,
                () => setState(() => _unit = AngleUnit.radians),
              ),
              _chip(
                'Deg',
                _unit == AngleUnit.degrees,
                () => setState(() => _unit = AngleUnit.degrees),
              ),
              _chip(
                'DMS',
                _unit == AngleUnit.degreesMinutesSeconds,
                () => setState(() => _unit = AngleUnit.degreesMinutesSeconds),
              ),
            ],
          ),
        ),
        Text('Angle labels', style: Theme.of(context).textTheme.labelLarge),
        Tooltip(
          message: 'Polar angle-label density',
          child: Wrap(
            spacing: 6,
            children: [
              for (final step in [30.0, 45.0, 15.0, 0.0])
                _chip(
                  step == 0 ? 'Off' : '${step.toInt()}°',
                  _labelStep == step,
                  () => setState(() => _labelStep = step),
                ),
            ],
          ),
        ),
        Tooltip(
          message:
              'Clip off-screen angle labels (default) or stick to all 4 edges',
          child: Wrap(
            spacing: 6,
            children: [
              _chip(
                'Sticky edges',
                _stickyEdgeLabels,
                () => setState(() => _stickyEdgeLabels = !_stickyEdgeLabels),
              ),
            ],
          ),
        ),
        Text('Point capture', style: Theme.of(context).textTheme.labelLarge),
        Tooltip(
          message: 'Grid capture mode for the draggable point',
          child: Wrap(
            spacing: 6,
            children: [
              for (final mode in DragSnapMode.values)
                _chip(
                  switch (mode) {
                    DragSnapMode.off => 'Off',
                    DragSnapMode.snapToGrid => 'Snap',
                    DragSnapMode.lockToGrid => 'Fixed',
                    DragSnapMode.automatic => 'Auto',
                  },
                  _capturing == mode,
                  () => setState(() => _capturing = mode),
                ),
            ],
          ),
        ),
        Text(
          'R = ${r.toStringAsFixed(2)}   φ = $angleText',
          key: const Key('polar-studio-params'),
        ),
      ],
      plot: Plot(
        spec: PlotSpec(
          series: [
            PolarSeries(
              rExpression:
                  '((px*px*px*px - 6*px*px*py*py + py*py*py*py)*cos(4*theta) + '
                  '4*px*py*(px*px - py*py)*sin(4*theta)) / '
                  '((px*px + py*py)*sqrt(px*px + py*py))',
              label: 'rose',
              color: Colors.indigo,
            ),
          ],
        ),
        viewport: const ViewportSpec(
          xMin: -6,
          xMax: 6,
          yMin: -6,
          yMax: 6,
          lockAspectRatio: true,
        ),
        grid: PolarGrid(
          showAngleLabels: _labelStep > 0,
          angleLabelStep: _labelStep > 0 ? _labelStep : null,
          stickyAngleLabels: _stickyEdgeLabels,
        ),
        scale: ScaleSpec(angleUnit: _unit),
        parameters: _parameters,
        draggablePoints: [
          DraggablePoint(
            xParam: 'px',
            yParam: 'py',
            label: 'P',
            snapMode: _capturing,
            radius: 9,
          ),
        ],
        controller: _controller,
      ),
    );
  }
}
