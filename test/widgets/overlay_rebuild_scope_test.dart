// Guards the per-frame rebuild scope of Plot's chrome overlays.
//
// A pan/zoom frame rebuilds the overlay stack, but the control dock, legend
// and pinch readout depend only on coarse inputs and must be reused (the
// identical widget instance short-circuits the framework's rebuild). These
// tests pin both halves of that contract: the overlays are *not* rebuilt on
// plain viewport motion, and they still update when the inputs they do
// depend on change.
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';
import 'package:plotter/src/widgets/overlays/coordinate_readout.dart';
import 'package:plotter/src/widgets/overlays/expression_legend.dart';

final _spec = PlotSpec(
  series: [
    FunctionSeries(expression: 'sin(x)'),
    FunctionSeries(expression: 'cos(x)'),
  ],
);

Widget _host({PlotController? controller, PlotSpec? spec}) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      width: 800,
      height: 600,
      child: Plot(spec: spec ?? _spec, controller: controller),
    ),
  ),
);

/// Counts how many times widgets of each runtime type are rebuilt while
/// [body] runs, using Flutter's rebuild logging.
Future<Map<String, int>> _rebuilds(Future<void> Function() body) async {
  final lines = <String>[];
  final originalPrint = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) {
    if (message != null) lines.add(message);
  };
  debugPrintRebuildDirtyWidgets = true;
  try {
    await body();
  } finally {
    debugPrintRebuildDirtyWidgets = false;
    debugPrint = originalPrint;
  }
  final counts = <String, int>{};
  final pattern = RegExp(r'^Building (\w+)');
  for (final line in lines) {
    final name = pattern.firstMatch(line)?.group(1);
    if (name != null) counts[name] = (counts[name] ?? 0) + 1;
  }
  return counts;
}

Future<TestGesture> _startPan(WidgetTester tester) async {
  final gesture = await tester.startGesture(const Offset(400, 300));
  // Clear the touch slop so the scale gesture is active.
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(const Offset(4, 2));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return gesture;
}

void main() {
  testWidgets('a pan frame does not rebuild dock, legend or pinch overlay', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 300));
    final gesture = await _startPan(tester);

    final counts = await _rebuilds(() async {
      await gesture.moveBy(const Offset(4, 2));
      await tester.pump(const Duration(milliseconds: 16));
    });

    // The paint layers still follow the viewport...
    expect(counts['ChromeCanvasLayer'], greaterThanOrEqualTo(1));
    expect(counts['StaticSeriesCanvas'], greaterThanOrEqualTo(1));
    // ...but the widget chrome is reused.
    expect(counts['ControlDock'], isNull, reason: 'dock must be reused');
    expect(counts['ExpressionLegend'], isNull, reason: 'legend must be reused');
    expect(counts['PinchZoomOverlay'], isNull, reason: 'pill must be reused');
    expect(counts['_DockButton'], isNull, reason: 'dock buttons reused');

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('dock still tracks reset/zoom state across viewport changes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = PlotController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller: controller));
    await tester.pump(const Duration(milliseconds: 300));

    ControlDock dock() => tester.widget<ControlDock>(find.byType(ControlDock));
    expect(dock().resetEnabled, isFalse, reason: 'pristine view: no reset');

    final gesture = await _startPan(tester);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(dock().resetEnabled, isTrue, reason: 'panned view enables reset');
    expect(dock().panZoom.panX, isNot(0.0));

    controller.resetViewport();
    // A ticker-driven animation needs one frame to start its clock.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 600));
    expect(dock().resetEnabled, isFalse, reason: 'reset disables the button');
  });

  testWidgets('legend follows a changed spec', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 300));
    ExpressionLegend legend() =>
        tester.widget<ExpressionLegend>(find.byType(ExpressionLegend));
    expect(legend().series, hasLength(2));

    await tester.pumpWidget(
      _host(
        spec: PlotSpec(
          series: [
            FunctionSeries(expression: 'sin(x)'),
            FunctionSeries(expression: 'cos(x)'),
            FunctionSeries(expression: 'x'),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(legend().series, hasLength(3), reason: 'spec change must rebuild');
  });

  testWidgets('trace readout follows the viewport while hovering', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = PlotController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller: controller));
    await tester.pump(const Duration(milliseconds: 300));

    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(300, 200)));
    await tester.pump(const Duration(milliseconds: 16));

    CoordinateReadout readout() =>
        tester.widget<CoordinateReadout>(find.byType(CoordinateReadout));
    final before = readout().panZoom;

    // Zoom while the mouse stays put: the readout must receive the new
    // viewport (stale values would show the wrong coordinate under it).
    controller.zoomIn();
    // A ticker-driven animation needs one frame to start its clock.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 600));
    expect(readout().panZoom, isNot(before));
    expect(readout().panZoom.zoom, greaterThan(before.zoom));
  });
}
