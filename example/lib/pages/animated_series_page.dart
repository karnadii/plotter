import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class AnimatedSeriesPage extends StatefulWidget {
  const AnimatedSeriesPage({super.key});

  @override
  State<AnimatedSeriesPage> createState() => _AnimatedSeriesPageState();
}

class _AnimatedSeriesPageState extends State<AnimatedSeriesPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  final PlotController _controller = PlotController();

  int _selectedTab = 0; // 0: Polar Rose, 1: Lissajous, 2: Desmos Waves

  double _a = 5.0;
  double _b = 6.0;
  double _theta = 0.0;
  static const _maxTheta = 12 * math.pi;

  double _lissajousA = 3.0;
  double _lissajousB = 4.0;
  double _lissajousT = 0.0;
  static const _maxT = 2 * math.pi;

  double _desmosT = 0.0;
  double _desmosSx = 3.0;
  double _desmosSy = 4.0;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..addListener(_onTick);
    if (!SemanticsBinding.instance.disableAnimations) {
      _animationController.repeat();
    }
  }

  void _onTick() {
    setState(() {
      if (_selectedTab == 0) {
        _theta = _animationController.value * _maxTheta;
      } else if (_selectedTab == 1) {
        _lissajousT = _animationController.value * _maxT;
      } else {
        _desmosT = _animationController.value * _maxT;
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onTabChanged(int index) {
    setState(() {
      _selectedTab = index;
      _animationController.duration = Duration(seconds: index == 1 ? 6 : 12);
      _animationController.repeat();
    });
  }

  void _togglePlay() {
    setState(() {
      if (_animationController.isAnimating) {
        _animationController.stop();
      } else {
        if (_animationController.value >= 0.999) {
          _animationController.forward(from: 0.0);
        } else {
          _animationController.repeat();
        }
      }
    });
  }

  ({
    PlotParameters parameters,
    PlotSpec spec,
    ViewportSpec viewport,
    String formula,
  })
  _build() {
    final theme = Theme.of(context);
    switch (_selectedTab) {
      case 0:
        return (
          parameters: PlotParameters({'a': _a, 'b': _b}),
          spec: PlotSpec(
            series: [
              PolarSeries(
                rExpression: 'sin((a/b)*theta)',
                thetaMin: '0',
                thetaMax: '$_maxTheta',
                color: theme.colorScheme.onSurface.withValues(alpha: 0.15),
                dashPattern: const [4, 4],
                lineWidth: 1.5,
                label: 'Rose Shadow',
              ),
              PolarSeries(
                rExpression: 'sin((a/b)*theta)',
                thetaMin: '0',
                thetaMax: '${_theta > 0 ? _theta : 0.0001}',
                color: theme.colorScheme.primary,
                lineWidth: 3.0,
                label: 'Rose Active',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -1.2,
            xMax: 1.2,
            yMin: -1.2,
            yMax: 1.2,
            lockAspectRatio: true,
          ),
          formula: 'r = sin((a / b) · θ)',
        );
      case 1:
        return (
          parameters: PlotParameters({'a': _lissajousA, 'b': _lissajousB}),
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: 'sin(a*t)',
                yExpression: 'sin(b*t)',
                tMin: '0',
                tMax: '$_maxT',
                color: theme.colorScheme.onSurface.withValues(alpha: 0.15),
                dashPattern: const [4, 4],
                lineWidth: 1.5,
                label: 'Lissajous Shadow',
              ),
              ParametricSeries(
                xExpression: 'sin(a*t)',
                yExpression: 'sin(b*t)',
                tMin: '0',
                tMax: '${_lissajousT > 0 ? _lissajousT : 0.0001}',
                color: theme.colorScheme.primary,
                lineWidth: 3.0,
                label: 'Lissajous Active',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -1.2,
            xMax: 1.2,
            yMin: -1.2,
            yMax: 1.2,
            lockAspectRatio: true,
          ),
          formula: 'x = sin(a · t) , y = sin(b · t)',
        );
      default:
        return (
          parameters: PlotParameters({
            'sx': _desmosSx,
            'sy': _desmosSy,
            'T': _desmosT,
          }),
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: 'cos(sx * t)',
                yExpression: 'sin(sy * t)',
                tMin: '0',
                tMax: '2 * pi',
                color: theme.colorScheme.onSurface.withValues(alpha: 0.15),
                dashPattern: const [4, 4],
                lineWidth: 1.5,
                label: 'Shadow',
              ),
              ParametricSeries(
                xExpression: 'cos(sx * t)',
                yExpression: 'sin(sy * t)',
                tMin: '0',
                tMax: 'T',
                color: Colors.blue,
                lineWidth: 3.0,
                label: 'Curve',
              ),
              FunctionSeries(
                expression: 'sin(sy * (x - 2 + T))',
                xMin: '2',
                xMax: '15',
                color: Colors.green,
                lineWidth: 2.0,
                label: 'Y Wave',
              ),
              ParametricSeries(
                xExpression: 'cos(sx * (t - 2 + T))',
                yExpression: 't',
                tMin: '2',
                tMax: '15',
                color: Colors.red,
                lineWidth: 2.0,
                label: 'X Wave',
              ),
              ParametricSeries(
                xExpression: 'cos(sx * T) + (2 - cos(sx * T)) * t',
                yExpression: 'sin(sy * T)',
                tMin: '0',
                tMax: '1',
                color: Colors.green.withValues(alpha: 0.5),
                lineWidth: 1.5,
                dashPattern: const [4, 4],
                label: 'x proj',
                showInLegend: false,
              ),
              ParametricSeries(
                xExpression: 'cos(sx * T)',
                yExpression: 'sin(sy * T) + (2 - sin(sy * T)) * t',
                tMin: '0',
                tMax: '1',
                color: Colors.red.withValues(alpha: 0.5),
                lineWidth: 1.5,
                dashPattern: const [4, 4],
                label: 'y proj',
                showInLegend: false,
              ),
              PointSeries(
                position: PlotPoint('cos(sx * T)', 'sin(sy * T)'),
                color: Colors.blue,
                lineWidth: 4,
                showInLegend: false,
              ),
              PointSeries(
                position: PlotPoint('2', 'sin(sy * T)'),
                color: Colors.green,
                lineWidth: 4,
                showInLegend: false,
              ),
              PointSeries(
                position: PlotPoint('cos(sx * T)', '2'),
                color: Colors.red,
                lineWidth: 4,
                showInLegend: false,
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
          formula: 'x = cos(sx · t), y = sin(sy · t)',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _build();

    return DemoScaffold(
      title: 'Animated Parameters',
      controller: _controller,
      formula: result.formula,
      description:
          'Use the play/pause control and the parameter sliders. The plot '
          'redraws each frame.',
      controls: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment<int>(
              value: 0,
              label: Text('Polar Rose'),
              icon: Icon(Icons.circle_outlined),
            ),
            ButtonSegment<int>(
              value: 1,
              label: Text('Lissajous'),
              icon: Icon(Icons.gesture),
            ),
            ButtonSegment<int>(
              value: 2,
              label: Text('Desmos'),
              icon: Icon(Icons.waves),
            ),
          ],
          selected: {_selectedTab},
          onSelectionChanged: (set) => _onTabChanged(set.first),
        ),
        const Divider(height: 24),
        _PlayRow(
          isPlaying: _animationController.isAnimating,
          onToggle: _togglePlay,
          label: _selectedTab == 0 ? 'θ' : 't',
          valueLabel: _selectedTab == 0
              ? '${(_theta / math.pi).toStringAsFixed(2)} π'
              : '${((_selectedTab == 1 ? _lissajousT : _desmosT) / math.pi).toStringAsFixed(2)} π',
          value: _selectedTab == 0
              ? _theta
              : (_selectedTab == 1 ? _lissajousT : _desmosT),
          max: _selectedTab == 0 ? _maxTheta : _maxT,
          onSeek: (v) {
            _animationController.stop();
            setState(() {
              if (_selectedTab == 0) {
                _theta = v;
              } else if (_selectedTab == 1) {
                _lissajousT = v;
              } else {
                _desmosT = v;
              }
              _animationController.value =
                  v / (_selectedTab == 0 ? _maxTheta : _maxT);
            });
          },
        ),
        const SizedBox(height: 12),
        _ParameterSlider(
          label: _selectedTab == 2 ? 'sx' : 'a',
          value: _selectedTab == 0
              ? _a
              : (_selectedTab == 1 ? _lissajousA : _desmosSx),
          onChanged: (v) => setState(() {
            if (_selectedTab == 0) {
              _a = v;
            } else if (_selectedTab == 1) {
              _lissajousA = v;
            } else {
              _desmosSx = v;
            }
          }),
        ),
        const SizedBox(height: 12),
        _ParameterSlider(
          label: _selectedTab == 2 ? 'sy' : 'b',
          value: _selectedTab == 0
              ? _b
              : (_selectedTab == 1 ? _lissajousB : _desmosSy),
          onChanged: (v) => setState(() {
            if (_selectedTab == 0) {
              _b = v;
            } else if (_selectedTab == 1) {
              _lissajousB = v;
            } else {
              _desmosSy = v;
            }
          }),
        ),
      ],
      plot: Plot(
        spec: result.spec,
        viewport: result.viewport,
        parameters: result.parameters,
        interaction: const PlotInteraction(
          enablePan: true,
          enableZoom: true,
          showZoomControls: true,
          showFullscreenButton: true,
          showHelpButton: false,
        ),
        grid: CartesianGrid(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          minorColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
          showMinor: true,
        ),
        controller: _controller,
      ),
    );
  }
}

class _PlayRow extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onToggle;
  final String label;
  final String valueLabel;
  final double value;
  final double max;
  final ValueChanged<double> onSeek;

  const _PlayRow({
    required this.isPlaying,
    required this.onToggle,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.max,
    required this.onSeek,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(
          onPressed: onToggle,
          icon: Icon(
            isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
            size: 36,
            color: theme.colorScheme.primary,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    valueLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8,
                  ),
                ),
                child: Slider(
                  value: value.clamp(0.0, max),
                  min: 0,
                  max: max,
                  onChanged: onSeek,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ParameterSlider extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  const _ParameterSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    value.toStringAsFixed(0),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8,
                  ),
                ),
                child: Slider(
                  value: value,
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
