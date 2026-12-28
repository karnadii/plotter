import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// End-to-end widget benchmark: build + layout + paint of a real [Plot].
///
/// The sampler-only suites (`animation_scenarios_benchmark_test.dart`) cannot
/// see widget rebuilds, layer churn, text layout or the sampling *phase* the
/// widget chooses for gestures. This suite pumps whole frames through
/// `testWidgets` and splits each frame into sampler time and everything else.
///
/// Timings are reported (never asserted — shared runners are noisy). The
/// assertions guard behaviour that the timings depend on: gestures must
/// sample in the interactive phase and auto-fit must not be re-derived once
/// it has been applied.
class _TimingSampler implements PlotSampler {
  final SyncExpressionSampler inner = SyncExpressionSampler();
  int micros = 0;
  final List<PlotSampleRequest> requests = [];

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    final sw = Stopwatch()..start();
    final future = inner.sample(request);
    late PlotFrame frame;
    // SyncExpressionSampler resolves synchronously.
    future.then((value) => frame = value);
    micros += sw.elapsedMicroseconds;
    requests.add(request);
    return SynchronousFuture<PlotFrame>(frame);
  }

  void reset() {
    micros = 0;
    requests.clear();
  }

  int get interactiveCount =>
      requests.where((r) => r.phase == PlotSamplingPhase.interactive).length;

  /// True when at least 90% of requests were progressive (a stray settled
  /// frame at a gesture boundary is allowed).
  bool get mostlyInteractive =>
      requests.isNotEmpty && interactiveCount >= requests.length * 0.9;
}

class _Host extends StatefulWidget {
  const _Host({required this.spec, required this.sampler, this.params});

  final PlotSpec spec;
  final PlotSampler sampler;
  final Map<String, double> Function(int frame)? params;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int frame = 0;

  void tick() => setState(() => frame++);

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 800,
        height: 600,
        child: Plot(
          spec: widget.spec,
          sampler: widget.sampler,
          parameters: PlotParameters(widget.params?.call(frame) ?? const {}),
          interaction: const PlotInteraction(enablePan: true, enableZoom: true),
        ),
      ),
    ),
  );
}

Map<String, double> _morph(int f) => {
  'phase': 0.1 * f,
  'spin': 0.17 * f,
  'a': 1.5 + 0.2 * math.sin(0.07 * f),
  'b': 0.6 + 0.1 * math.cos(0.05 * f),
  'r': 1.0,
};

const int _frames = 40;

class _Result {
  _Result(this.medianMs, this.p90Ms, this.maxMs, this.samplerMs, this.sampler);

  /// Cost of the frame that restores full quality after motion stops (the
  /// settle timer fires inside it), or `null` when not measured.
  double? settleMs;
  final double medianMs;
  final double p90Ms;
  final double maxMs;
  final double samplerMs;
  final _TimingSampler sampler;
}

_Result _summarize(List<int> micros, _TimingSampler sampler) {
  final sorted = [...micros]..sort();
  double ms(int i) => sorted[i] / 1000;
  return _Result(
    ms(sorted.length ~/ 2),
    ms((sorted.length * 0.9).floor()),
    ms(sorted.length - 1),
    sampler.micros / 1000 / micros.length,
    sampler,
  );
}

void _report(String name, _Result r, {String extra = ''}) {
  debugPrint(
    'BENCH E2E $name: median ${r.medianMs.toStringAsFixed(2)} ms, '
    'p90 ${r.p90Ms.toStringAsFixed(2)} ms, max ${r.maxMs.toStringAsFixed(2)} ms '
    '(sampler ${r.samplerMs.toStringAsFixed(2)} ms/frame, '
    '${r.sampler.interactiveCount}/${r.sampler.requests.length} interactive)'
    '${r.settleMs == null ? '' : ', settle frame ${r.settleMs!.toStringAsFixed(2)} ms'}'
    '$extra',
  );
}

Future<_Result> _paramAnimation(WidgetTester tester, PlotSpec spec) async {
  await tester.binding.setSurfaceSize(const Size(800, 600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final sampler = _TimingSampler();
  await tester.pumpWidget(_Host(spec: spec, sampler: sampler, params: _morph));
  await tester.pump(const Duration(milliseconds: 200));
  final host = tester.state<_HostState>(find.byType(_Host));
  for (var i = 0; i < 4; i++) {
    host.tick();
    await tester.pump(const Duration(milliseconds: 16));
  }
  sampler.reset();
  final times = <int>[];
  for (var i = 0; i < _frames; i++) {
    host.tick();
    final sw = Stopwatch()..start();
    await tester.pump(const Duration(milliseconds: 16));
    times.add(sw.elapsedMicroseconds);
  }
  final result = _summarize(times, sampler);
  // The settle timer fires inside this pump; its frame restores full quality.
  final settle = Stopwatch()..start();
  await tester.pump(const Duration(milliseconds: 200));
  result.settleMs = settle.elapsedMicroseconds / 1000;
  await tester.pump(const Duration(milliseconds: 100));
  return result;
}

Future<_Result> _pan(WidgetTester tester, PlotSpec spec) async {
  await tester.binding.setSurfaceSize(const Size(800, 600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final sampler = _TimingSampler();
  await tester.pumpWidget(
    _Host(spec: spec, sampler: sampler, params: (_) => _morph(0)),
  );
  await tester.pump(const Duration(milliseconds: 200));
  final gesture = await tester.startGesture(const Offset(400, 300));
  for (var i = 0; i < 4; i++) {
    await gesture.moveBy(const Offset(4, 2));
    await tester.pump(const Duration(milliseconds: 16));
  }
  sampler.reset();
  final times = <int>[];
  for (var i = 0; i < _frames; i++) {
    final sw = Stopwatch()..start();
    await gesture.moveBy(const Offset(4, 2));
    await tester.pump(const Duration(milliseconds: 16));
    times.add(sw.elapsedMicroseconds);
  }
  final result = _summarize(times, sampler);
  await gesture.up();
  final settle = Stopwatch()..start();
  await tester.pump(const Duration(milliseconds: 200));
  result.settleMs = settle.elapsedMicroseconds / 1000;
  await tester.pump(const Duration(milliseconds: 100));
  return result;
}

Future<_Result> _pinch(WidgetTester tester, PlotSpec spec) async {
  await tester.binding.setSurfaceSize(const Size(800, 600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final sampler = _TimingSampler();
  await tester.pumpWidget(
    _Host(spec: spec, sampler: sampler, params: (_) => _morph(0)),
  );
  await tester.pump(const Duration(milliseconds: 200));
  final a = await tester.startGesture(const Offset(350, 300), pointer: 1);
  final b = await tester.startGesture(const Offset(450, 300), pointer: 2);
  for (var i = 0; i < 4; i++) {
    await a.moveBy(const Offset(-2, 0));
    await b.moveBy(const Offset(2, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  sampler.reset();
  final times = <int>[];
  for (var i = 0; i < _frames; i++) {
    final sw = Stopwatch()..start();
    await a.moveBy(const Offset(-2, 0));
    await b.moveBy(const Offset(2, 0));
    await tester.pump(const Duration(milliseconds: 16));
    times.add(sw.elapsedMicroseconds);
  }
  final result = _summarize(times, sampler);
  await a.up();
  await b.up();
  await tester.pump(const Duration(milliseconds: 300));
  return result;
}

Future<_Result> _hover(WidgetTester tester, PlotSpec spec) async {
  await tester.binding.setSurfaceSize(const Size(800, 600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final sampler = _TimingSampler();
  await tester.pumpWidget(
    _Host(spec: spec, sampler: sampler, params: (_) => _morph(0)),
  );
  await tester.pump(const Duration(milliseconds: 200));
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(const Offset(300, 250)));
  await tester.pump(const Duration(milliseconds: 16));
  sampler.reset();
  final times = <int>[];
  for (var i = 0; i < _frames; i++) {
    final sw = Stopwatch()..start();
    await tester.sendEventToBinding(
      mouse.hover(Offset(300 + i * 5.0, 250 + (i % 7) * 3.0)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    times.add(sw.elapsedMicroseconds);
  }
  return _summarize(times, sampler);
}

final PlotSpec _single = PlotSpec(
  series: [FunctionSeries(expression: 'sin(a*x + phase) + 0.2*cos(b*x)')],
);

final PlotSpec _many = PlotSpec(
  series: [
    for (var i = 0; i < 24; i++)
      ParametricSeries(
        xExpression: '${1 + i * 0.1}*cos(3*t + phase)',
        yExpression: '${1 + i * 0.1}*sin(4*t - spin)',
        tMin: '0',
        tMax: '4 * pi',
      ),
  ],
);

final PlotSpec _mixed = PlotSpec(
  series: [
    FunctionSeries(expression: 'sin(a*x + phase)'),
    ParametricSeries(
      xExpression: 'r*cos(3*t + phase)',
      yExpression: 'r*sin(4*t - spin)',
      tMin: '0',
      tMax: '4 * pi',
    ),
    PolarSeries(rExpression: '2 + cos(5*theta + phase)'),
    ImplicitSeries(expression: 'x^2 + a*y^2 - 9 + sin(phase)'),
    VectorFieldSeries(dxExpression: 'sin(y + phase)', dyExpression: 'cos(x)'),
    HeatmapSeries(expression: 'sin(x + phase)*cos(y)'),
  ],
);

void main() {
  group('widget end-to-end frame cost', () {
    testWidgets('single function: parameter animation', (tester) async {
      final r = await _paramAnimation(tester, _single);
      _report('single function param animation', r);
      expect(r.sampler.requests, isNotEmpty);
      expect(r.sampler.mostlyInteractive, isTrue);
    });

    testWidgets('single function: pan and pinch sample progressively', (
      tester,
    ) async {
      final pan = await _pan(tester, _single);
      _report('single function pan', pan);
      expect(
        pan.sampler.mostlyInteractive,
        isTrue,
        reason: 'pan frames must use the interactive sampling phase',
      );
      final pinch = await _pinch(tester, _single);
      _report('single function pinch', pinch);
      expect(
        pinch.sampler.mostlyInteractive,
        isTrue,
        reason: 'pinch frames must use the interactive sampling phase',
      );
    });

    testWidgets('auto-fit is not re-derived after it was applied', (
      tester,
    ) async {
      final r = await _paramAnimation(tester, _single);
      expect(
        r.sampler.requests.where((q) => q.config.viewport.isFitted),
        isEmpty,
        reason: 'steady-state frames must not recompute the auto-fit window',
      );
    });

    testWidgets('hover cost stays off the sampler', (tester) async {
      final single = await _hover(tester, _single);
      _report('single function hover', single);
      expect(
        single.sampler.requests,
        isEmpty,
        reason: 'hover must not resample',
      );
      _report('many-24 hover', await _hover(tester, _many));
      _report('mixed-6 hover', await _hover(tester, _mixed));
    });

    testWidgets('24 parametric curves', (tester) async {
      _report('many-24 param animation', await _paramAnimation(tester, _many));
      _report('many-24 pan', await _pan(tester, _many));
      _report('many-24 pinch', await _pinch(tester, _many));
    });

    testWidgets('mixed 6 families', (tester) async {
      _report('mixed-6 param animation', await _paramAnimation(tester, _mixed));
      _report('mixed-6 pan', await _pan(tester, _mixed));
      _report('mixed-6 pinch', await _pinch(tester, _mixed));
    });
  });
}
