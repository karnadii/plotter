import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Deliberate animation stress demo.
///
/// Three scenarios share one global transport (plus per-track scrubbing):
/// a five-series / four-clock polar scene with live geometry transforms, a
/// viewport-only scene where an animated `zoom` lives in the bounds, and a
/// transform-only scene with rotating and orbiting polygons. All clocks are
/// owned by this page — plotter only receives the resulting [PlotParameters].
class AnimationStressPage extends StatefulWidget {
  /// Creates the stress-test page.
  const AnimationStressPage({super.key});

  @override
  State<AnimationStressPage> createState() => _AnimationStressPageState();
}

/// Whether a clock loops (jumps back to `min`) or bounces (reverses).
enum _TrackMode { loop, bounce }

/// One independently-owned animation clock and its parameter mapping.
class _Track {
  _Track({
    required this.name,
    required this.label,
    required this.min,
    required this.max,
    required this.duration,
    required this.mode,
    required this.startPhase,
    required TickerProvider vsync,
    required VoidCallback onTick,
  }) {
    _controller = AnimationController(vsync: vsync, duration: duration);
    _animation = Tween<double>(begin: min, end: max).animate(_controller);
    if (startPhase != 0) {
      _controller.value = startPhase.clamp(0.0, 1.0);
    }
    _controller.addListener(onTick);
    play();
  }

  /// Parameter identifier used inside series expressions.
  final String name;

  /// Short UI label for the scrub row.
  final String label;

  /// Lower bound of the mapped parameter.
  final double min;

  /// Upper bound of the mapped parameter.
  final double max;

  /// Wall-clock duration of one sweep.
  final Duration duration;

  /// Loop or bounce behaviour.
  final _TrackMode mode;

  /// Initial fraction of the sweep (staggers the tracks).
  final double startPhase;

  late final AnimationController _controller;
  late final Animation<double> _animation;

  /// Current mapped parameter value.
  double get value => _animation.value;

  /// Whether this clock is currently running.
  bool get isAnimating => _controller.isAnimating;

  /// Starts (or resumes) this clock in its configured mode.
  void play() {
    if (mode == _TrackMode.bounce) {
      _controller.repeat(reverse: true);
    } else {
      _controller.repeat();
    }
  }

  /// Pauses this clock in place.
  void pause() => _controller.stop();

  /// Seeks this clock to a value in `[min, max]` and pauses it.
  void seek(double value) {
    _controller.stop();
    _controller.value = ((value - min) / (max - min)).clamp(0.0, 1.0);
  }

  /// Releases the underlying ticker.
  void dispose() => _controller.dispose();
}

class _AnimationStressPageState extends State<AnimationStressPage>
    with TickerProviderStateMixin {
  final PlotController _controller = PlotController();
  final math.Random _random = math.Random();
  Timer? _scrubTimer;

  // 0: full, 1: viewport, 2: transforms, 3: zoom, 4: frequency,
  // 5: discontinuity, 6: many-series, 7: auto-fit, 8: rapid scrub.
  int _tab = 0;
  List<_Track> _tracks = const [];

  @override
  void initState() {
    super.initState();
    _buildTracks();
  }

  @override
  void dispose() {
    _scrubTimer?.cancel();
    for (final track in _tracks) {
      track.dispose();
    }
    super.dispose();
  }

  /// Jumps every clock to a random value every frame for one second —
  /// a burst of cache invalidations that exposes stale-frame bugs.
  void _scrubStorm() {
    _scrubTimer?.cancel();
    var ticks = 0;
    _scrubTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!mounted || ticks++ >= 60) {
        timer.cancel();
        return;
      }
      setState(() {
        for (final track in _tracks) {
          track.seek(
            track.min + _random.nextDouble() * (track.max - track.min),
          );
        }
      });
    });
  }

  void _buildTracks() {
    for (final track in _tracks) {
      track.dispose();
    }
    void onTick() {
      if (mounted) setState(() {});
    }

    _Track clock(
      String name,
      double min,
      double max,
      double seconds,
      _TrackMode mode, [
      double startPhase = 0,
    ]) => _Track(
      name: name,
      label: name,
      min: min,
      max: max,
      duration: Duration(milliseconds: (seconds * 1000).round()),
      mode: mode,
      startPhase: startPhase,
      vsync: this,
      onTick: onTick,
    );

    switch (_tab) {
      case 0:
        _tracks = [
          _Track(
            name: 'petals',
            label: 'petals',
            min: 3,
            max: 11,
            duration: const Duration(seconds: 24),
            mode: _TrackMode.bounce,
            startPhase: 0.6,
            vsync: this,
            onTick: onTick,
          ),
          _Track(
            name: 'wave',
            label: 'wave',
            min: -9,
            max: -2,
            duration: const Duration(seconds: 18),
            mode: _TrackMode.bounce,
            startPhase: 0.7,
            vsync: this,
            onTick: onTick,
          ),
          _Track(
            name: 'spin',
            label: 'spin',
            min: 0,
            max: 2 * math.pi,
            duration: const Duration(seconds: 12),
            mode: _TrackMode.loop,
            startPhase: 0,
            vsync: this,
            onTick: onTick,
          ),
          _Track(
            name: 'pulse',
            label: 'pulse',
            min: 0.85,
            max: 1.15,
            duration: const Duration(seconds: 4),
            mode: _TrackMode.bounce,
            startPhase: 0.5,
            vsync: this,
            onTick: onTick,
          ),
        ];
      case 1:
        _tracks = [
          _Track(
            name: 'phase',
            label: 'phase',
            min: 0,
            max: 2 * math.pi,
            duration: const Duration(seconds: 12),
            mode: _TrackMode.loop,
            startPhase: 0,
            vsync: this,
            onTick: onTick,
          ),
          _Track(
            name: 'zoom',
            label: 'zoom',
            min: 1.1,
            max: 2.0,
            duration: const Duration(seconds: 9),
            mode: _TrackMode.bounce,
            startPhase: 0,
            vsync: this,
            onTick: onTick,
          ),
        ];
      case 2:
        _tracks = [
          clock('spin', 0, 2 * math.pi, 10, _TrackMode.loop),
          clock('pulse', 0.75, 1.15, 4, _TrackMode.bounce),
        ];
      case 3: // Zoom Sweep
        _tracks = [
          clock('zm', 1, 20, 10, _TrackMode.bounce),
          clock('phase', 0, 2 * math.pi, 14, _TrackMode.loop),
        ];
      case 4: // High Frequency
        _tracks = [
          clock('freq', 20, 80, 8, _TrackMode.bounce),
          clock('phase', 0, 2 * math.pi, 6, _TrackMode.loop),
        ];
      case 5: // Discontinuity
        _tracks = [
          clock('k', 1, 4, 10, _TrackMode.bounce),
          clock('phase', 0, 2 * math.pi, 8, _TrackMode.loop),
        ];
      case 6: // Many Series
        _tracks = [
          clock('phase', 0, 2 * math.pi, 12, _TrackMode.loop),
          clock('spin', 0, 2 * math.pi, 9, _TrackMode.loop),
        ];
      case 7: // AutoFit
        _tracks = [
          clock('rad', 0.5, 2.5, 6, _TrackMode.bounce),
          clock('phase', 0, 2 * math.pi, 10, _TrackMode.loop),
        ];
      default: // Rapid Scrub
        _tracks = [
          clock('phase', 0, 2 * math.pi, 0.3, _TrackMode.loop),
          clock('spin', 0, 2 * math.pi, 0.7, _TrackMode.bounce),
        ];
    }
  }

  void _onTabChanged(int index) {
    setState(() {
      _tab = index;
      _buildTracks();
    });
  }

  void _togglePlay() {
    setState(() {
      final playing = _tracks.any((track) => track.isAnimating);
      for (final track in _tracks) {
        if (playing) {
          track.pause();
        } else {
          track.play();
        }
      }
    });
  }

  double _v(String name) => _tracks.firstWhere((t) => t.name == name).value;

  static List<Offset> _regularPolygon(int sides, double radius) => [
    for (var i = 0; i < sides; i++)
      Offset(
        radius * math.cos(2 * math.pi * i / sides),
        radius * math.sin(2 * math.pi * i / sides),
      ),
  ];

  static List<Offset> _circle(double radius, {int segments = 32}) => [
    for (var i = 0; i < segments; i++)
      Offset(
        radius * math.cos(2 * math.pi * i / segments),
        radius * math.sin(2 * math.pi * i / segments),
      ),
  ];

  ({PlotSpec spec, ViewportSpec viewport, PlotGrid grid, bool hideAxes})
  _scene() {
    switch (_tab) {
      case 0:
        final spin = _v('spin');
        final pulse = _v('pulse');
        return (
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: 'cos(petals*t)*cos(t)',
                yExpression: 'cos(petals*t)*sin(t)',
                tMin: '0',
                tMax: '20 * pi',
                color: const Color(0xFFFF5DA2),
                lineWidth: 1.6,
                label: 'rose',
              ),
              ParametricSeries(
                xExpression: '0.82*cos(wave*t + spin)*cos(t)',
                yExpression: '0.82*cos(wave*t + spin)*sin(t)',
                tMin: '0',
                tMax: '20 * pi',
                style: const SeriesStyle(
                  color: Color(0xFF4CC9F0),
                  lineWidth: 1.0,
                  opacity: 0.75,
                ),
                label: 'echo',
              ),
              ParametricSeries(
                xExpression: '0.94*cos(t) + 0.28*cos(7*t + spin)',
                yExpression: '0.94*sin(t) + 0.28*sin(7*t + spin)',
                tMin: '0',
                tMax: '2 * pi',
                style: const SeriesStyle(
                  color: Color(0xFFB8F2E6),
                  lineWidth: 1.0,
                  dashPattern: [3, 4],
                ),
                label: 'ring',
              ),
              DataSeries(
                data: _regularPolygon(6, 1.12),
                showPoints: false,
                showLines: true,
                closed: true,
                transform: DataSeriesTransform(
                  rotation: spin,
                  scale: Offset(pulse, pulse),
                ),
                color: const Color(0xFFFDE74C),
                lineWidth: 0.9,
                dashPattern: const [2, 6],
                label: 'hexagon',
              ),
              PointSeries(
                position: PlotPoint(
                  '1.12*pulse*cos(spin)',
                  '1.12*pulse*sin(spin)',
                ),
                style: SeriesStyle(
                  color: const Color(0xFFF97316),
                  pointShape: PointShape.circle,
                  pointRadius: 4 + 3 * pulse,
                ),
                label: 'vertex',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -1.35,
            xMax: 1.35,
            yMin: -1.35,
            yMax: 1.35,
            lockAspectRatio: true,
          ),
          grid: const PolarGrid(radialLineCount: 6, showRadiusLabels: false),
          hideAxes: true,
        );
      case 1:
        final zoom = _v('zoom');
        return (
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: 'sin(3*t + phase)',
                yExpression: 'sin(4*t)',
                color: const Color(0xFF22D3EE),
                lineWidth: 1.6,
                label: 'Lissajous',
              ),
              ParametricSeries(
                xExpression: '0.55*sin(5*t - phase)',
                yExpression: '0.55*cos(4*t)',
                style: const SeriesStyle(
                  color: Color(0xFFF472B6),
                  lineWidth: 1.0,
                  opacity: 0.7,
                  dashPattern: [4, 4],
                ),
                label: 'echo',
              ),
              PointSeries(
                position: PlotPoint('sin(4*phase)', 'sin(4*phase)'),
                style: const SeriesStyle(
                  color: Color(0xFFF97316),
                  pointShape: PointShape.circle,
                  pointRadius: 6,
                ),
                label: 'rider',
              ),
            ],
          ),
          viewport: ViewportSpec(
            xMin: -zoom,
            xMax: zoom,
            yMin: -zoom,
            yMax: zoom,
            lockAspectRatio: true,
          ),
          grid: const CartesianGrid(showMinor: true),
          hideAxes: false,
        );
      case 2:
        final spin = _v('spin');
        final pulse = _v('pulse');
        return (
          spec: PlotSpec(
            series: [
              DataSeries(
                data: _regularPolygon(6, 1.25),
                showPoints: false,
                showLines: true,
                closed: true,
                filled: true,
                transform: DataSeriesTransform(
                  rotation: spin,
                  scale: Offset(pulse, pulse),
                ),
                style: const SeriesStyle(
                  color: Color(0xFF38BDF8),
                  lineWidth: 2,
                  fillColor: Color(0xFF0EA5E9),
                  fillOpacity: 0.12,
                ),
                label: 'hexagon',
              ),
              DataSeries(
                data: _regularPolygon(3, 0.72),
                showPoints: false,
                showLines: true,
                closed: true,
                transform: DataSeriesTransform(
                  rotation: -2 * spin,
                  translation: Offset(
                    0.72 * math.cos(spin),
                    0.72 * math.sin(spin),
                  ),
                ),
                color: const Color(0xFFFDE047),
                lineWidth: 1.5,
                dashPattern: const [5, 3],
                label: 'triangle',
              ),
              DataSeries(
                data: _circle(0.1),
                showPoints: false,
                showLines: false,
                filled: true,
                style: const SeriesStyle(
                  color: Color(0xFFF97316),
                  lineWidth: 0,
                  fillColor: Color(0xFFF97316),
                  fillOpacity: 0.9,
                ),
                label: 'core',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -1.7,
            xMax: 1.7,
            yMin: -1.7,
            yMax: 1.7,
            lockAspectRatio: true,
          ),
          grid: const CartesianGrid(showMinor: true),
          hideAxes: false,
        );
      case 3: // Zoom Sweep — high-frequency curve under 1× → 20× zoom.
        final zm = _v('zm');
        final half = 1.2 / zm;
        return (
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: '(0.8 + 0.2*cos(7*t + phase))*cos(t)',
                yExpression: '(0.8 + 0.2*cos(7*t + phase))*sin(t)',
                tMin: '0',
                tMax: '12 * pi',
                color: const Color(0xFFF472B6),
                lineWidth: 1.5,
                label: 'zoom wave',
              ),
              PolarSeries(
                rExpression: '0.6 + 0.35*cos(11*theta + phase)',
                thetaMax: '6 * pi',
                style: const SeriesStyle(
                  color: Color(0xFF22D3EE),
                  lineWidth: 1.2,
                  opacity: 0.8,
                ),
                label: 'zoom rose',
              ),
            ],
          ),
          viewport: ViewportSpec(
            xMin: -half,
            xMax: half,
            yMin: -half,
            yMax: half,
            lockAspectRatio: true,
          ),
          grid: const CartesianGrid(showMinor: true),
          hideAxes: false,
        );
      case 4: // High Frequency — rising frequency + refinement cap.
        return (
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: 'sin(freq*t)*cos(t)',
                yExpression: 'sin(freq*t)*sin(t)',
                tMin: '0',
                tMax: '6 * pi',
                color: const Color(0xFFA78BFA),
                lineWidth: 1.3,
                label: 'fast wave',
              ),
              PolarSeries(
                rExpression: '0.5 + 0.4*sin(freq*theta + phase)',
                thetaMax: '4 * pi',
                style: const SeriesStyle(
                  color: Color(0xFF34D399),
                  lineWidth: 1.1,
                  opacity: 0.85,
                ),
                label: 'fast rose',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -1.1,
            xMax: 1.1,
            yMin: -1.1,
            yMax: 1.1,
            lockAspectRatio: true,
          ),
          grid: const CartesianGrid(showMinor: true),
          hideAxes: false,
        );
      case 5: // Discontinuity — poles and domain breaks while animating.
        return (
          spec: PlotSpec(
            series: [
              FunctionSeries(
                expression: 'tan(k*x + phase)',
                xMin: '-pi',
                xMax: 'pi',
                color: const Color(0xFFFB7185),
                lineWidth: 1.6,
                label: 'tan',
              ),
              FunctionSeries(
                expression: '1/(x - 0.3*sin(phase))',
                xMin: '-3',
                xMax: '3',
                color: const Color(0xFF60A5FA),
                lineWidth: 1.4,
                label: 'reciprocal',
              ),
              ParametricSeries(
                xExpression: 'cos(t) + 0.3*cos(9*t + phase)',
                yExpression: 'sin(t) + 0.3*sin(9*t + phase)',
                tMin: '0',
                tMax: '2 * pi',
                domainPredicate: 'cos(t) > 0',
                style: const SeriesStyle(
                  color: Color(0xFFFBBF24),
                  lineWidth: 1.5,
                  dashPattern: [4, 3],
                ),
                label: 'predicate arc',
              ),
            ],
          ),
          viewport: const ViewportSpec(
            xMin: -3.4,
            xMax: 3.4,
            yMin: -3.4,
            yMax: 3.4,
            lockAspectRatio: true,
          ),
          grid: const CartesianGrid(showMinor: true),
          hideAxes: false,
        );
      case 6: // Many Series — two dozen curves in one cache pool.
        return (
          spec: PlotSpec(
            series: [
              for (var i = 0; i < 24; i++)
                ParametricSeries(
                  xExpression:
                      '${(0.35 + i * 0.026).toStringAsFixed(3)}*cos(${(i + 1)}*t + phase)',
                  yExpression:
                      '${(0.35 + i * 0.026).toStringAsFixed(3)}*sin(${(i + 1)}*t + spin)',
                  tMin: '0',
                  tMax: '4 * pi',
                  style: SeriesStyle(
                    color: HSVColor.fromAHSV(
                      1,
                      (i * 360 / 24) % 360,
                      0.7,
                      0.95,
                    ).toColor(),
                    lineWidth: 0.9,
                    opacity: 0.75,
                  ),
                  label: 'curve $i',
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
          grid: const CartesianGrid(showMinor: true),
          hideAxes: false,
        );
      case 7: // AutoFit — bounds change every frame.
        return (
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: 'rad*cos(3*t + phase) + 0.2*cos(11*t)',
                yExpression: 'rad*sin(3*t + phase) + 0.2*sin(11*t)',
                tMin: '0',
                tMax: '4 * pi',
                color: const Color(0xFF2DD4BF),
                lineWidth: 1.6,
                label: 'breathing',
              ),
              PointSeries(
                position: PlotPoint('rad*cos(phase)', 'rad*sin(phase)'),
                style: const SeriesStyle(
                  color: Color(0xFFF97316),
                  pointShape: PointShape.circle,
                  pointRadius: 6,
                ),
                label: 'tip',
              ),
            ],
          ),
          viewport: const ViewportSpec(),
          grid: const CartesianGrid(showMinor: true),
          hideAxes: false,
        );
      default: // Rapid Scrub — very fast clocks + scrub storm.
        return (
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: 'cos(5*t + phase)*cos(t)',
                yExpression: 'cos(5*t + spin)*sin(t)',
                tMin: '0',
                tMax: '10 * pi',
                color: const Color(0xFF38BDF8),
                lineWidth: 1.5,
                label: 'fast rose',
              ),
              PolarSeries(
                rExpression: '0.7 + 0.25*cos(7*theta + phase)',
                thetaMax: '4 * pi',
                style: const SeriesStyle(
                  color: Color(0xFFF472B6),
                  lineWidth: 1.2,
                  opacity: 0.8,
                ),
                label: 'fast ring',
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
          grid: const CartesianGrid(showMinor: true),
          hideAxes: false,
        );
    }
  }

  static const _titles = [
    'Full Stress',
    'Viewport Only',
    'Transforms Only',
    'Zoom Sweep',
    'High Frequency',
    'Discontinuity',
    'Many Series',
    'AutoFit',
    'Rapid Scrub',
  ];
  static const _formulas = [
    'petals ∈ [3,11] · wave ∈ [-9,-2] · spin ∈ [0,2π] · pulse ∈ [0.85,1.15]',
    'phase ∈ [0,2π] · zoom ∈ [1.1,2.0] → viewport bounds',
    'spin ∈ [0,2π] · pulse ∈ [0.75,1.15] → geometry transforms',
    'zoom ∈ [1,20] · phase ∈ [0,2π] → screen-space refinement',
    'freq ∈ [20,80] · phase ∈ [0,2π] → adaptive sampling cap',
    'k ∈ [1,4] · phase ∈ [0,2π] → tan, 1/x, domain predicates',
    '24 parametric curves · phase + spin → cache thrash',
    'radius ∈ [0.5,2.5] → auto-fit re-resolution every frame',
    'phase + spin on 0.3s / 0.7s clocks → cache invalidation storm',
  ];
  static const _descriptions = [
    'Two 20π sweeps, an epicycloid, a rotating/breathing hexagon and a dot '
        'pinned to its vertex — four clocks, one polar grid.',
    'The orange dot rides the curve while the window breathes. zoom lives '
        'only in the viewport bounds (the heavier re-resolution path).',
    'A spinning, breathing hexagon; a counter-rotating orbiting triangle; '
        'and a filled core. No curves — transform bugs are easy to spot.',
    'Zoom 1× → 20× over a high-frequency curve: it must stay smooth at '
        'every scale, not collapse into long straight chords.',
    'Rising frequency while the sweep morphs — stresses the sampling cap '
        'and the screen-space refinement threshold.',
    'tan(x), reciprocals and a domain predicate: watch for broken segments '
        'and spurious chords across the poles while the clocks run.',
    'Two dozen independently-phased curves sharing one cache pool — a '
        'frame-budget and cache-thrash stress.',
    'Series bounds change every frame with auto-fit enabled, forcing a '
        'viewport re-resolution on every tick.',
    'Very fast clocks plus a scrub-storm button that jumps all tracks to '
        'random values — a stale-frame / cache-invalidation stress.',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scene = _scene();
    final playing = _tracks.any((track) => track.isAnimating);

    return DemoScaffold(
      title: 'Animation Stress Test',
      controller: _controller,
      formula: _formulas[_tab],
      description: _descriptions[_tab],
      controls: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var i = 0; i < _titles.length; i++)
              ChoiceChip(
                label: Text(_titles[i]),
                selected: _tab == i,
                onSelected: (_) => _onTabChanged(i),
              ),
          ],
        ),
        const Divider(height: 24),
        Row(
          children: [
            IconButton(
              onPressed: _togglePlay,
              icon: Icon(
                playing ? Icons.pause_circle_filled : Icons.play_circle_filled,
                size: 36,
                color: theme.colorScheme.primary,
              ),
            ),
            Expanded(
              child: Text(playing ? 'Pause all tracks' : 'Play all tracks'),
            ),
            Text(
              '${_tracks.length} clocks',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        if (_tab == 8) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _scrubStorm,
            icon: const Icon(Icons.bolt),
            label: const Text('Scrub storm (1s)'),
          ),
        ],
        const SizedBox(height: 8),
        for (final track in _tracks)
          _TrackRow(
            track: track,
            onSeek: (value) => setState(() => track.seek(value)),
          ),
      ],
      plot: Plot(
        spec: scene.spec,
        viewport: scene.viewport,
        grid: scene.grid,
        xAxis: scene.hideAxes ? AxisStyle.hidden : const AxisStyle(),
        yAxis: scene.hideAxes ? AxisStyle.hidden : const AxisStyle(),
        parameters: PlotParameters({
          for (final track in _tracks) track.name: track.value,
        }),
        interaction: const PlotInteraction(
          enablePan: true,
          enableZoom: true,
          showZoomControls: true,
          showFullscreenButton: true,
          showHelpButton: false,
        ),
        theme: PlotTheme.fromThemeData(theme).copyWith(
          legend: LegendStyle.hidden,
          coordinateReadout: const CoordinateReadoutStyle(showReadout: false),
        ),
        controller: _controller,
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  final _Track track;
  final ValueChanged<double> onSeek;

  const _TrackRow({required this.track, required this.onSeek});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(track.label, style: theme.textTheme.labelLarge),
        ),
        Expanded(
          child: Slider(
            value: track.value.clamp(track.min, track.max),
            min: track.min,
            max: track.max,
            onChanged: onSeek,
          ),
        ),
        SizedBox(
          width: 64,
          child: Text(
            track.value.toStringAsFixed(2),
            textAlign: TextAlign.right,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFamily: 'monospace',
            ),
          ),
        ),
      ],
    );
  }
}
