import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Counts how often a frame is made, and keeps the requests.
final class _Counting implements PlotSampler {
  final SyncExpressionSampler _inner = SyncExpressionSampler();
  final List<PlotSampleRequest> requests = [];

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    requests.add(request);
    return _inner.sample(request);
  }
}

final class _Host extends PlotSeries {
  _Host();

  @override
  String defaultLabel(int index) => 'host';

  @override
  List<Object?> get props => baseProps;
}

final class _HostSample extends SampledSeries {
  const _HostSample(super.source);

  @override
  ViewportRange get xExtent => const ViewportRange(100, 200);

  @override
  ViewportRange get yExtent => const ViewportRange(-7, 3);
}

final class _HostRenderer extends SeriesRenderer {
  const _HostRenderer();

  @override
  SampledSeries sample(PlotSeries series, SeriesSampleContext context) =>
      _HostSample(series);

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {}
}

void main() {
  final data = DataSeries(data: const [Offset(0, 0), Offset(100, 10)]);
  final longer = DataSeries(data: const [Offset(0, 0), Offset(300, 10)]);

  late PlotController controller;
  setUp(() => controller = PlotController());
  tearDown(() => controller.dispose());

  Future<void> show(
    WidgetTester tester, {
    List<PlotSeries>? series,
    ViewportSpec? viewport,
    PlotTheme? theme,
    ScaleSpec? scale,
    PlotSampler? sampler,
    PlotParameters parameters = PlotParameters.empty,
    PlotRenderers renderers = const PlotRenderers.empty(),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Plot(
          controller: controller,
          spec: PlotSpec(series: series ?? [data]),
          viewport: viewport,
          theme: theme,
          scale: scale,
          sampler: sampler,
          parameters: parameters,
          renderers: renderers,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double right() => controller.renderedBounds.xMax;

  testWidgets('bounds that are given are shown as they are', (tester) async {
    await show(
      tester,
      viewport: const ViewportSpec(xMin: 20, xMax: 40, yMin: 1, yMax: 9),
    );
    final view = controller.renderedBounds;
    expect(
      [view.xMin, view.xMax, view.yMin, view.yMax],
      [
        closeTo(20, 1e-9),
        closeTo(40, 1e-9),
        closeTo(1, 1e-9),
        closeTo(9, 1e-9),
      ],
    );
  });

  testWidgets('one given bound stays while the others are fitted', (
    tester,
  ) async {
    await show(tester, viewport: const ViewportSpec(yMin: 0));
    expect(controller.renderedBounds.yMin, closeTo(0, 1e-9));
    expect(right(), closeTo(110, 1e-6));
  });

  testWidgets('the fitted frame is not sampled twice', (tester) async {
    final sampler = _Counting();
    await show(tester, sampler: sampler);
    expect(sampler.requests, hasLength(1));
    // The view belongs to the user from here on.
    controller.animatePanZoom(const PanZoom(panX: 5));
    await tester.pumpAndSettle();
    expect(sampler.requests.last.config.viewport.isFitted, isFalse);
  });

  testWidgets('other data and another scale are fitted again', (tester) async {
    await show(tester);
    expect(right(), closeTo(110, 1e-6));
    await show(tester, series: [longer]);
    expect(right(), closeTo(330, 1e-6));
    await show(
      tester,
      series: [longer],
      scale: const ScaleSpec(yScale: ScaleType.logarithmic),
    );
    expect(controller.renderedBounds.yMin, greaterThan(0));
  });

  group('Someone who looks at a part', () {
    Future<void> zoom(WidgetTester tester) async {
      await show(tester);
      controller.zoomIn();
      await tester.pumpAndSettle();
      controller.mutatePanZoom((view) => view.copyWith(panX: 10));
      await tester.pumpAndSettle();
    }

    testWidgets('keeps it when the data grow, and Reset shows them all', (
      tester,
    ) async {
      await zoom(tester);
      final before = controller.renderedBounds;
      await show(tester, series: [longer]);
      expect(controller.renderedBounds, before);
      expect(controller.canUndo, isTrue);
      controller.resetViewport();
      await tester.pumpAndSettle();
      expect(right(), closeTo(330, 1e-6));
    });

    testWidgets('goes along when they are somewhere else', (tester) async {
      await zoom(tester);
      await show(
        tester,
        series: [
          DataSeries(data: const [Offset(1000, 0), Offset(2000, 10)]),
        ],
      );
      expect(right(), closeTo(2100, 1e-6));
      expect(controller.panZoom, const PanZoom());
    });

    testWidgets('starts anew on another scale', (tester) async {
      await zoom(tester);
      await show(tester, scale: ScaleSpec.logY);
      expect(controller.panZoom, const PanZoom());
      expect(right(), closeTo(110, 1e-6));
      expect(controller.canUndo, isFalse);
    });

    testWidgets("with a sampler of the app's own as well", (tester) async {
      final sampler = _Counting();
      await show(tester, sampler: sampler);
      controller.zoomIn();
      await tester.pumpAndSettle();
      final before = controller.renderedBounds;
      await show(tester, sampler: sampler, series: [longer]);
      expect(controller.renderedBounds, before);
      controller.resetViewport();
      await tester.pumpAndSettle();
      expect(right(), greaterThan(300));
    });
  });

  testWidgets('a shape does not run away from the finger that moves it', (
    tester,
  ) async {
    var end = const Offset(4, 4);
    final views = <ViewportSpec>[];
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Plot(
            controller: controller,
            spec: PlotSpec(
              series: [
                DataSeries(data: [Offset.zero, end]),
              ],
            ),
            tool: PlotTool(
              onDragStart: (_) => true,
              onDragUpdate: (at) => setState(() => end = at.world),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = controller.renderedBounds;
    final finger = await tester.startGesture(const Offset(600, 200));
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(30, 0));
      await tester.pump();
      views.add(controller.renderedBounds);
    }
    expect(views, everyElement(before));
    await finger.up();
    await tester.pumpAndSettle();
    expect(controller.renderedBounds, before);
  });

  testWidgets('parameters and themes leave the view alone', (tester) async {
    final figure = [
      CircleSeries(center: const PlotPoint('a', '0'), radius: '1'),
    ];
    await show(
      tester,
      series: figure,
      parameters: const PlotParameters({'a': 0}),
    );
    final before = right();
    await show(
      tester,
      series: figure,
      parameters: const PlotParameters({'a': 50}),
      theme: PlotTheme.dark(),
    );
    expect(right(), before);
  });

  group('Home', () {
    const near = ViewportSpec(xMin: 0, xMax: 1, yMin: 0, yMax: 1);

    testWidgets('shows all the data, and Reset goes back', (tester) async {
      await show(tester, viewport: near);
      controller.fitToData();
      await tester.pumpAndSettle();
      expect(right(), closeTo(110, 1e-6));
      controller.resetViewport();
      await tester.pumpAndSettle();
      expect(right(), closeTo(1, 1e-9));
    });

    testWidgets('outlasts a change of the theme', (tester) async {
      await show(tester, viewport: near);
      controller.fitToData();
      await tester.pumpAndSettle();
      await show(tester, viewport: near, theme: PlotTheme.dark());
      expect(right(), closeTo(110, 1e-6));
      controller.resetViewport();
      await tester.pumpAndSettle();
      expect(right(), closeTo(1, 1e-9));
    });

    testWidgets("knows a series type of the host's own", (tester) async {
      await show(
        tester,
        series: [_Host()],
        viewport: near,
        renderers: const PlotRenderers.empty().withSeries<_Host>(
          const _HostRenderer(),
        ),
      );
      controller.fitToData();
      await tester.pumpAndSettle();
      expect(right(), closeTo(210, 1e-6));
    });
  });
}
