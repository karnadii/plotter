// Recipes 1–3 and 5 of doc/extension-cookbook.md, verbatim in shape: they must
// compile against the public barrel and draw without throwing.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

// -- Recipe 1: custom series + renderer ------------------------------------
class MySeries extends PlotSeries {
  MySeries(this.value) : super(label: 'mine');
  final double value;
  @override
  List<Object?> get props => [value, ...baseProps];
  @override
  String defaultLabel(int i) => 'mine';
}

int _drawn = 0;

class MyRenderer extends SeriesRenderer {
  @override
  void render(
    Canvas c,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    final v = (sampled.source as MySeries).value;
    final x = ctx;
    c.drawCircle(Offset(x.mapX(v), x.mapY(v)), 4, Paint()..color = color);
    _drawn++;
  }
}

// -- Recipe 1b: taking part in auto-fit and POIs ----------------------------
final class MyFitSample extends SampledSeries {
  const MyFitSample(super.source, this.xExtent, this.yExtent, this.pois);
  @override
  final ViewportRange? xExtent;
  @override
  final ViewportRange? yExtent;
  final List<SampledPoint> pois;
  @override
  List<SampledPoint> get pointsOfInterest => pois;
}

class MyFitRenderer extends SeriesRenderer {
  @override
  SampledSeries? sample(PlotSeries series, SeriesSampleContext context) {
    final s = series as MySeries;
    final scale = context.evaluate('k', 0);
    return MyFitSample(
      s,
      ViewportRange(-s.value, s.value),
      ViewportRange(-scale, scale),
      [SampledPoint(x: 0, y: 0, valid: true, poiKind: PoiKind.root)],
    );
  }

  @override
  void render(
    Canvas c,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {}
}

// -- Recipe 2: custom parser -----------------------------------------------
int _parsed = 0;

final class SawParser extends ExpressionParser {
  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) {
    _parsed++;
    return x % 1;
  }
}

// -- Recipe 3: custom sampler + sampled data -------------------------------
final class MySample extends SampledSeries {
  const MySample(super.source);
  @override
  ViewportRange? get xExtent => const ViewportRange(-3, 4);
  @override
  ViewportRange? get yExtent => const ViewportRange(-2, 5);
  @override
  List<SampledPoint> get pointsOfInterest => const [];
}

final class MySampler implements PlotSampler {
  const MySampler();
  @override
  Future<PlotFrame> sample(PlotSampleRequest r) => SynchronousFuture(
    PlotFrame(
      series: [for (final s in r.spec.series) MySample(s)],
      revision: r.revision,
    ),
  );
}

// -- Recipe 5: chrome passes ------------------------------------------------
int _gridPasses = 0;
int _labelPasses = 0;

class MyGrid extends ChromeRenderer {
  const MyGrid();
  @override
  void render(Canvas canvas, PlotRenderContext context) => _gridPasses++;
}

class MyLabels extends ChromeRenderer {
  const MyLabels();
  @override
  void render(Canvas canvas, PlotRenderContext context) => _labelPasses++;
}

Widget _host(Widget plot) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 300, height: 200, child: plot)),
);

void main() {
  testWidgets('recipe 1: per-plot renderer draws a custom series', (
    tester,
  ) async {
    _drawn = 0;
    await tester.pumpWidget(
      _host(
        Plot(
          spec: PlotSpec(series: [MySeries(1)]),
          renderers: PlotRenderers(series: {MySeries: MyRenderer()}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_drawn, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe 1b: a custom series fits the view and reports POIs', (
    tester,
  ) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Plot(
          spec: PlotSpec(series: [MySeries(50)]),
          viewport: const ViewportSpec(),
          parameters: const PlotParameters({'k': 20}),
          renderers: PlotRenderers(series: {MySeries: MyFitRenderer()}),
          controller: controller,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final b = controller.renderedBounds;
    expect(b.xMin, lessThanOrEqualTo(-50));
    expect(b.xMax, greaterThanOrEqualTo(50));
    expect(b.yMin, lessThanOrEqualTo(-20));
    expect(b.yMax, greaterThanOrEqualTo(20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe 2: a custom parser evaluates the curve', (tester) async {
    _parsed = 0;
    await tester.pumpWidget(
      _host(
        Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
          sampler: SyncExpressionSampler(parser: SawParser()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_parsed, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe 3: a custom sampler with its own sampled type', (
    tester,
  ) async {
    _drawn = 0;
    await tester.pumpWidget(
      _host(
        Plot(
          spec: PlotSpec(series: [MySeries(1)]),
          sampler: const MySampler(),
          renderers: PlotRenderers(series: {MySample: MyRenderer()}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_drawn, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe 5: chrome passes are replaced through PlotRenderers', (
    tester,
  ) async {
    _gridPasses = 0;
    _labelPasses = 0;
    await tester.pumpWidget(
      _host(
        Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
          renderers: const PlotRenderers.empty()
              .withChrome(ChromeLayer.grid, const MyGrid())
              .withChrome(ChromeLayer.labels, const MyLabels()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_gridPasses, greaterThan(0));
    expect(_labelPasses, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
