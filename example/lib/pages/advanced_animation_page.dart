import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Advanced Desmos / GeoGebra-style animation constructions, rebuilt from
/// first principles with the plotter series API.
///
/// Every clock is owned by this page; plotter only receives the resulting
/// [PlotParameters]. The scenes are the ones that define the graphing-calculator
/// animation vernacular: Fourier epicycles, a Spirograph, a string-art
/// envelope, Kepler's orbit, a rolling cycloid and a shape morph.
class AdvancedAnimationPage extends StatefulWidget {
  /// Creates the advanced animation showcase.
  const AdvancedAnimationPage({super.key});

  @override
  State<AdvancedAnimationPage> createState() => _AdvancedAnimationPageState();
}

/// One host-owned animation clock mapped onto a named parameter.
class _Clock {
  _Clock({
    required this.name,
    required this.label,
    required this.min,
    required this.max,
    required Duration duration,
    required this.bounce,
    required TickerProvider vsync,
    required VoidCallback onTick,
  }) {
    _controller = AnimationController(vsync: vsync, duration: duration);
    _animation = Tween<double>(begin: min, end: max).animate(_controller);
    _controller.addListener(onTick);
    // The page has a button for people who asked for less motion.
    if (!SemanticsBinding.instance.disableAnimations) play();
  }

  final String name;
  final String label;
  final double min;
  final double max;

  /// Whether the value goes back at the end instead of starting again.
  final bool bounce;
  late final AnimationController _controller;
  late final Animation<double> _animation;

  double get value => _animation.value;
  bool get isAnimating => _controller.isAnimating;

  void pause() => _controller.stop();
  void play() => _controller.repeat(reverse: bounce);
  void seek(double value) {
    _controller.stop();
    _controller.value = ((value - min) / (max - min)).clamp(0.0, 1.0);
  }

  void dispose() => _controller.dispose();
}

/// A complex Fourier coefficient of the classic heart curve.
class _FourierTerm {
  const _FourierTerm(this.frequency, this.re, this.im);

  final int frequency;
  final double re;
  final double im;

  double get radius => math.sqrt(re * re + im * im);
}

/// Discrete Fourier coefficients of `x = sin^3 t`,
/// `y = (13 cos t - 5 cos 2t - 2 cos 3t - cos 4t) / 16`.
///
/// The analytic heart has exactly eight non-zero terms (k = +/-1..4); the
/// DFT recovers them and the epicycle chain redraws the curve exactly.
List<_FourierTerm> _computeHeartTerms() {
  const sampleCount = 128;
  final terms = <_FourierTerm>[];
  for (var k = -4; k <= 4; k++) {
    var re = 0.0;
    var im = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final t = 2 * math.pi * i / sampleCount;
      final x = math.pow(math.sin(t), 3).toDouble();
      final y =
          (13 * math.cos(t) -
              5 * math.cos(2 * t) -
              2 * math.cos(3 * t) -
              math.cos(4 * t)) /
          16;
      final cos = math.cos(k * t);
      final sin = math.sin(k * t);
      re += x * cos + y * sin;
      im += y * cos - x * sin;
    }
    re /= sampleCount;
    im /= sampleCount;
    if (math.sqrt(re * re + im * im) > 1e-6) {
      terms.add(_FourierTerm(k, re, im));
    }
  }
  return terms;
}

List<_FourierTerm>? _heartTermsCache;
List<_FourierTerm> get _heartTerms => _heartTermsCache ??= _computeHeartTerms();

/// Solves Kepler's equation `E - e sin E = M` by Newton iteration.
double _eccentricAnomaly(double meanAnomaly, double eccentricity) {
  var e = meanAnomaly;
  for (var i = 0; i < 8; i++) {
    final f = e - eccentricity * math.sin(e) - meanAnomaly;
    final fp = 1 - eccentricity * math.cos(e);
    final next = e - f / fp;
    if ((next - e).abs() < 1e-12) return next;
    e = next;
  }
  return e;
}

class _AdvancedAnimationPageState extends State<AdvancedAnimationPage>
    with TickerProviderStateMixin {
  final PlotController _controller = PlotController();
  int _tab = 0;
  List<_Clock> _clocks = const [];

  static const _titles = [
    'Fourier epicycles',
    'Spirograph',
    'String-art envelope',
    "Kepler's orbit",
    'Rolling cycloid',
    'Shape morph',
  ];

  static const _formulas = [
    r'z(t) = Σ cₖ e^{ikt},  k = ±1…±4   ·   x = sin³t,  y = (13cos t − 5cos2t − 2cos3t − cos4t)/16',
    r'x = (R−r)cos t + d·cos((R−r)t/r),   y = (R−r)sin t − d·sin((R−r)t/r)',
    r'join n → (k·n mod N) on a circle:  k=2 → cardioid,  k=3 → nephroid',
    r'E − e·sin E = M,   x = a·cos E + ae,   y = b·sin E,   b = a√(1−e²)',
    r'x = r(t − sin t),   y = r(1 − cos t)   ·   one arch, wheel rolls without slipping',
    r'(x, y) = R(spin)·((1−m)·heart(t) + m·circle(t)),   m ∈ [0, 1]',
  ];

  static const _descriptions = [
    'Eight rotating vectors, tip-to-tail, redraw the heart exactly. Each circle is one Fourier term; negative frequencies spin clockwise.',
    'A pen fixed to a circle rolling inside another. R, r and d set the lobe count and how loopy the pattern becomes.',
    'Straight chords alone create a curved envelope. Sweep the multiplier and watch a cardioid emerge from the strings.',
    'Uniform mean anomaly becomes non-uniform eccentric anomaly through Newton iteration; the radius vector sweeps equal areas.',
    'The point on a rolling wheel traces the cycloid. Spokes make the no-slip rotation visible.',
    'A linear blend in parameter space morphs the classic Fourier heart into a circle and back while rotating inside stationary guides.',
  ];

  @override
  void initState() {
    super.initState();
    _buildClocks();
  }

  @override
  void dispose() {
    for (final clock in _clocks) {
      clock.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  void _buildClocks() {
    for (final clock in _clocks) {
      clock.dispose();
    }
    void onTick() {
      if (mounted) setState(() {});
    }

    _clocks = switch (_tab) {
      0 => [
        _clock('t', 'trace t', 0, 2 * math.pi, 9, false, onTick),
        _clock('terms', 'epicycles', 1, 8, 7, true, onTick),
      ],
      1 => [
        _clock('phase', 'roll phase', 0, 6 * math.pi, 14, false, onTick),
        _clock('penD', 'pen offset', 2, 6, 9, true, onTick),
      ],
      2 => [
        _clock('k', 'multiplier', 1, 3.2, 11, true, onTick),
        _clock('rotation', 'rotate', 0, 2 * math.pi, 24, false, onTick),
      ],
      3 => [
        _clock('mean', 'mean anomaly', 0, 2 * math.pi, 11, false, onTick),
        _clock('orbE', 'eccentricity', 0.2, 0.8, 13, true, onTick),
      ],
      4 => [
        _clock('phase', 'roll phase', 0, 2 * math.pi, 9, false, onTick),
        _clock('rad', 'wheel radius', 0.6, 1.2, 10, true, onTick),
      ],
      _ => [
        _clock('morph', 'morph', 0, 1, 7, true, onTick),
        _clock('spin', 'spin', 0, 2 * math.pi, 18, false, onTick),
      ],
    };
  }

  _Clock _clock(
    String name,
    String label,
    double min,
    double max,
    int seconds,
    bool bounce,
    VoidCallback onTick,
  ) {
    return _Clock(
      name: name,
      label: label,
      min: min,
      max: max,
      duration: Duration(seconds: seconds),
      bounce: bounce,
      vsync: this,
      onTick: onTick,
    );
  }

  double _v(String name) =>
      _clocks.firstWhere((clock) => clock.name == name).value;

  void _onTabChanged(int index) {
    setState(() {
      _tab = index;
      _buildClocks();
    });
  }

  void _togglePlay() {
    final playing = _clocks.any((clock) => clock.isAnimating);
    for (final clock in _clocks) {
      if (playing) {
        clock.pause();
      } else {
        clock.play();
      }
    }
    setState(() {});
  }

  ({
    PlotSpec spec,
    ViewportSpec viewport,
    PlotGrid grid,
    bool hideAxes,
    Map<String, double> extraParameters,
  })
  _scene() {
    switch (_tab) {
      case 0:
        return _fourierScene();
      case 1:
        return _spirographScene();
      case 2:
        return _stringArtScene();
      case 3:
        return _keplerScene();
      case 4:
        return _cycloidScene();
      default:
        return _morphScene();
    }
  }

  // -- Scene 1: Fourier epicycles -------------------------------------------

  ({
    PlotSpec spec,
    ViewportSpec viewport,
    PlotGrid grid,
    bool hideAxes,
    Map<String, double> extraParameters,
  })
  _fourierScene() {
    final t = _v('t');
    final count = _v('terms').round().clamp(1, _heartTerms.length);
    var cx = 0.0;
    var cy = 0.0;
    final circles = <PlotSeries>[];
    final spokes = <PlotSeries>[];
    for (final term in _heartTerms.take(count)) {
      final angle = term.frequency * t;
      final dx = term.re * math.cos(angle) - term.im * math.sin(angle);
      final dy = term.re * math.sin(angle) + term.im * math.cos(angle);
      circles.add(
        CircleSeries(
          center: PlotPoint.fromOffset(pt(cx, cy)),
          radius: '${term.radius}',
          showInLegend: false,
          style: const SeriesStyle(color: Color(0x66A1A1AA), lineWidth: 1.2),
        ),
      );
      spokes.add(
        SegmentSeries(
          start: PlotPoint.fromOffset(pt(cx, cy)),
          end: PlotPoint.fromOffset(pt(cx + dx, cy + dy)),
          showInLegend: false,
          style: const SeriesStyle(color: Color(0xFFF4F4F5), lineWidth: 1.4),
        ),
      );
      cx += dx;
      cy += dy;
    }
    final spec = PlotSpec(
      series: [
        ...circles,
        ...spokes,
        ParametricSeries(
          xExpression: 'sin(t)^3',
          yExpression: '(13*cos(t) - 5*cos(2*t) - 2*cos(3*t) - cos(4*t))/16',
          tMin: '0',
          tMax: t.toString(),
          label: 'traced heart',
          style: const SeriesStyle(color: Color(0xFFF43F5E), lineWidth: 3),
        ),
        PointSeries(
          position: PlotPoint('tipX', 'tipY'),
          showInLegend: false,
          style: const SeriesStyle(
            color: Color(0xFFFDE047),
            pointShape: PointShape.circle,
          ),
        ),
      ],
    );
    return (
      spec: spec,
      viewport: const ViewportSpec(
        xMin: -1.5,
        xMax: 1.5,
        yMin: -1.4,
        yMax: 1.2,
      ),
      grid: PlotGrid.none,
      hideAxes: true,
      extraParameters: {'tipX': cx, 'tipY': cy},
    );
  }

  // -- Scene 2: Spirograph --------------------------------------------------

  ({
    PlotSpec spec,
    ViewportSpec viewport,
    PlotGrid grid,
    bool hideAxes,
    Map<String, double> extraParameters,
  })
  _spirographScene() {
    const bigR = 5.0;
    const smallR = 3.0;
    final d = _v('penD');
    final phase = _v('phase');
    final factor = (bigR - smallR) / smallR;
    final rollingX = (bigR - smallR) * math.cos(phase);
    final rollingY = (bigR - smallR) * math.sin(phase);
    final penX = rollingX + d * math.cos(factor * phase);
    final penY = rollingY - d * math.sin(factor * phase);
    final spec = PlotSpec(
      series: [
        ParametricSeries(
          xExpression: '2*cos(t+phase)+penD*cos(0.6666666666666666*(t+phase))',
          yExpression: '2*sin(t+phase)-penD*sin(0.6666666666666666*(t+phase))',
          tMin: '0',
          tMax: '6 * pi',
          label: 'hypotrochoid',
          style: const SeriesStyle(color: Color(0xFF60A5FA), lineWidth: 2.2),
        ),
        ParametricSeries(
          xExpression: '2*cos(t+phase)+penD*cos(0.6666666666666666*(t+phase))',
          yExpression: '2*sin(t+phase)-penD*sin(0.6666666666666666*(t+phase))',
          tMin: '0',
          tMax: phase.toString(),
          showInLegend: false,
          style: const SeriesStyle(color: Color(0xFFF472B6), lineWidth: 3),
        ),
        CircleSeries(
          center: PlotPoint.zero,
          radius: '$bigR',
          showInLegend: false,
          style: const SeriesStyle(color: Color(0x55A1A1AA), lineWidth: 1.5),
        ),
        CircleSeries(
          center: PlotPoint.fromOffset(pt(rollingX, rollingY)),
          radius: '$smallR',
          showInLegend: false,
          style: const SeriesStyle(color: Color(0xFFA78BFA), lineWidth: 1.8),
        ),
        SegmentSeries(
          start: PlotPoint.fromOffset(pt(rollingX, rollingY)),
          end: PlotPoint.fromOffset(pt(penX, penY)),
          showInLegend: false,
          style: const SeriesStyle(color: Color(0xFFFDE047), lineWidth: 2),
        ),
        PointSeries(
          position: PlotPoint('penX', 'penY'),
          showInLegend: false,
          style: const SeriesStyle(
            color: Color(0xFFF43F5E),
            pointShape: PointShape.circle,
          ),
        ),
      ],
    );
    return (
      spec: spec,
      viewport: ViewportSpec.square(9),
      grid: PlotGrid.none,
      hideAxes: true,
      extraParameters: {'penX': penX, 'penY': penY},
    );
  }

  // -- Scene 3: String-art envelope -----------------------------------------

  ({
    PlotSpec spec,
    ViewportSpec viewport,
    PlotGrid grid,
    bool hideAxes,
    Map<String, double> extraParameters,
  })
  _stringArtScene() {
    const pointCount = 60;
    final k = _v('k');
    final rotation = _v('rotation');
    const radius = 1.15;
    final chords = <PlotSeries>[];
    for (var n = 0; n < pointCount; n++) {
      final a = 2 * math.pi * n / pointCount + rotation;
      final b = k * 2 * math.pi * n / pointCount + rotation;
      chords.add(
        SegmentSeries(
          start: PlotPoint.fromOffset(
            pt(radius * math.cos(a), radius * math.sin(a)),
          ),
          end: PlotPoint.fromOffset(
            pt(radius * math.cos(b), radius * math.sin(b)),
          ),
          showInLegend: false,
          style: SeriesStyle(
            color: Color.fromRGBO(
              96 + ((n * 7) % 120),
              165,
              250 - ((n * 3) % 80),
              0.42,
            ),
            lineWidth: 0.9,
          ),
        ),
      );
    }
    final spec = PlotSpec(
      series: [
        CircleSeries(
          center: PlotPoint.zero,
          radius: '$radius',
          showInLegend: false,
          style: const SeriesStyle(color: Color(0xFF71717A), lineWidth: 1.2),
        ),
        ...chords,
      ],
    );
    return (
      spec: spec,
      viewport: ViewportSpec.square(1.5),
      grid: PlotGrid.none,
      hideAxes: true,
      extraParameters: const <String, double>{},
    );
  }

  // -- Scene 4: Kepler's orbit ----------------------------------------------

  ({
    PlotSpec spec,
    ViewportSpec viewport,
    PlotGrid grid,
    bool hideAxes,
    Map<String, double> extraParameters,
  })
  _keplerScene() {
    const a = 2.0;
    final eccentricity = _v('orbE');
    final b = a * math.sqrt(1 - eccentricity * eccentricity);
    final e = _eccentricAnomaly(_v('mean'), eccentricity);
    final planetX = a * math.cos(e) + a * eccentricity;
    final planetY = b * math.sin(e);
    final spec = PlotSpec(
      series: [
        ParametricSeries(
          xExpression: '2*cos(t) + 2*orbE',
          yExpression: '2*sqrt(1 - orbE^2)*sin(t)',
          tMin: '0',
          tMax: '2 * pi',
          label: 'ellipse',
          style: const SeriesStyle(color: Color(0xFF60A5FA), lineWidth: 2.2),
        ),
        SegmentSeries(
          start: PlotPoint.zero,
          end: PlotPoint.fromOffset(pt(planetX, planetY)),
          showInLegend: false,
          style: const SeriesStyle(color: Color(0xAAFDE047), lineWidth: 1.6),
        ),
        PointSeries(
          position: PlotPoint('0', '0'),
          label: 'focus',
          style: const SeriesStyle(
            color: Color(0xFFFDE047),
            pointShape: PointShape.diamond,
          ),
        ),
        PointSeries(
          position: PlotPoint('focusX', '0'),
          label: 'other focus',
          style: const SeriesStyle(
            color: Color(0xFFA78BFA),
            pointShape: PointShape.diamond,
          ),
        ),
        PointSeries(
          position: PlotPoint('planetX', 'planetY'),
          label: 'planet',
          style: const SeriesStyle(
            color: Color(0xFFF43F5E),
            pointShape: PointShape.circle,
          ),
        ),
      ],
    );
    return (
      spec: spec,
      viewport: const ViewportSpec(xMin: -3.2, xMax: 5.2, yMin: -3, yMax: 3),
      grid: CartesianGrid.majorOnly,
      hideAxes: false,
      extraParameters: {
        'planetX': planetX,
        'planetY': planetY,
        'focusX': 2 * a * eccentricity,
      },
    );
  }

  // -- Scene 5: Rolling cycloid ---------------------------------------------

  ({
    PlotSpec spec,
    ViewportSpec viewport,
    PlotGrid grid,
    bool hideAxes,
    Map<String, double> extraParameters,
  })
  _cycloidScene() {
    final phase = _v('phase');
    final radius = _v('rad');
    const shift = math.pi;
    final wheelX = radius * phase - shift;
    final penX = radius * (phase - math.sin(phase)) - shift;
    final penY = radius * (1 - math.cos(phase));
    final spokes = <PlotSeries>[
      for (var i = 0; i < 8; i++)
        SegmentSeries(
          start: PlotPoint.fromOffset(pt(wheelX, radius)),
          end: PlotPoint.fromOffset(
            pt(
              wheelX + radius * math.cos(phase + 2 * math.pi * i / 8),
              radius + radius * math.sin(phase + 2 * math.pi * i / 8),
            ),
          ),
          showInLegend: false,
          style: const SeriesStyle(color: Color(0x88A1A1AA), lineWidth: 1),
        ),
    ];
    final spec = PlotSpec(
      series: [
        ParametricSeries(
          xExpression: 'rad*(t - sin(t)) - 3.141592653589793',
          yExpression: 'rad*(1 - cos(t))',
          tMin: '0',
          tMax: '2 * pi',
          label: 'one arch',
          style: const SeriesStyle(color: Color(0x66A1A1AA), lineWidth: 1.6),
        ),
        ParametricSeries(
          xExpression: 'rad*(t - sin(t)) - 3.141592653589793',
          yExpression: 'rad*(1 - cos(t))',
          tMin: '0',
          tMax: phase.toString(),
          showInLegend: false,
          style: const SeriesStyle(color: Color(0xFF34D399), lineWidth: 3),
        ),
        CircleSeries(
          center: PlotPoint.fromOffset(pt(wheelX, radius)),
          radius: '$radius',
          showInLegend: false,
          style: const SeriesStyle(color: Color(0xFFA78BFA), lineWidth: 2),
        ),
        ...spokes,
        PointSeries(
          position: PlotPoint('penX', 'penY'),
          showInLegend: false,
          style: const SeriesStyle(
            color: Color(0xFFF43F5E),
            pointShape: PointShape.circle,
          ),
        ),
      ],
    );
    return (
      spec: spec,
      viewport: const ViewportSpec(xMin: -4.2, xMax: 4.2, yMin: -0.4, yMax: 3),
      grid: PlotGrid.none,
      hideAxes: true,
      extraParameters: {'penX': penX, 'penY': penY},
    );
  }

  // -- Scene 6: Shape morph -------------------------------------------------

  ({
    PlotSpec spec,
    ViewportSpec viewport,
    PlotGrid grid,
    bool hideAxes,
    Map<String, double> extraParameters,
  })
  _morphScene() {
    final spin = _v('spin');
    const heartX = 'sin(t)^3';
    const heartY = '(13*cos(t) - 5*cos(2*t) - 2*cos(3*t) - cos(4*t))/16';
    const circleX = 'cos(t)';
    const circleY = 'sin(t)';
    const morphX = '(1-morph)*($heartX) + morph*($circleX)';
    const morphY = '(1-morph)*($heartY) + morph*($circleY)';
    final spec = PlotSpec(
      series: [
        ParametricSeries(
          xExpression: heartX,
          yExpression: heartY,
          tMin: '0',
          tMax: '2 * pi',
          label: 'heart',
          showInLegend: false,
          style: const SeriesStyle(
            color: Color(0x55F43F5E),
            lineWidth: 1.2,
            dashPattern: [4, 4],
          ),
        ),
        ParametricSeries(
          xExpression: circleX,
          yExpression: circleY,
          tMin: '0',
          tMax: '2 * pi',
          label: 'circle',
          showInLegend: false,
          style: const SeriesStyle(
            color: Color(0x5560A5FA),
            lineWidth: 1.2,
            dashPattern: [4, 4],
          ),
        ),
        ParametricSeries(
          xExpression: '($morphX)*cs - ($morphY)*ss',
          yExpression: '($morphX)*ss + ($morphY)*cs',
          tMin: '0',
          tMax: '2 * pi',
          label: 'morph',
          style: const SeriesStyle(color: Color(0xFFFDE047), lineWidth: 3),
        ),
      ],
    );
    return (
      spec: spec,
      viewport: ViewportSpec.square(1.6),
      grid: PlotGrid.none,
      hideAxes: true,
      extraParameters: {'cs': math.cos(spin), 'ss': math.sin(spin)},
    );
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene();
    final playing = _clocks.any((clock) => clock.isAnimating);
    final theme = Theme.of(context);

    return DemoScaffold(
      title: 'Advanced Animations',
      formula: _formulas[_tab],
      description: _descriptions[_tab],
      controller: _controller,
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
        const Divider(),
        Row(
          children: [
            IconButton(
              icon: Icon(
                playing ? Icons.pause_circle_filled : Icons.play_circle_filled,
              ),
              onPressed: _togglePlay,
            ),
            Expanded(
              child: Text(playing ? 'Pause all clocks' : 'Play all clocks'),
            ),
            Text('${_clocks.length} clocks', style: theme.textTheme.bodySmall),
          ],
        ),
        for (final clock in _clocks)
          _ClockRow(
            clock: clock,
            onSeek: (value) => setState(() => clock.seek(value)),
          ),
      ],
      plot: Plot(
        spec: scene.spec,
        viewport: scene.viewport,
        grid: scene.grid,
        xAxis: scene.hideAxes ? AxisStyle.hidden : const AxisStyle(),
        yAxis: scene.hideAxes ? AxisStyle.hidden : const AxisStyle(),
        parameters: PlotParameters({
          for (final clock in _clocks) clock.name: clock.value,
          ...scene.extraParameters,
        }),
        interaction: const PlotInteraction(
          enablePan: true,
          enableZoom: true,
          showZoomControls: true,
          showHelpButton: false,
        ),
        theme: PlotTheme.fromThemeData(theme).copyWith(
          legend: LegendStyle.hidden,
          coordinateReadout: CoordinateReadoutStyle(showReadout: false),
        ),
        controller: _controller,
      ),
    );
  }
}

/// A single labelled parameter scrubber, mirroring the animation stress page.
class _ClockRow extends StatelessWidget {
  const _ClockRow({required this.clock, required this.onSeek});

  final _Clock clock;
  final ValueChanged<double> onSeek;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            clock.label,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: Slider(
            value: clock.value.clamp(clock.min, clock.max),
            min: clock.min,
            max: clock.max,
            onChanged: onSeek,
          ),
        ),
        SizedBox(
          width: 68,
          child: Text(
            clock.value.toStringAsFixed(2),
            textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
      ],
    );
  }
}

/// Small helper that keeps geometry construction readable.
Offset pt(double x, double y) => Offset(x, y);
