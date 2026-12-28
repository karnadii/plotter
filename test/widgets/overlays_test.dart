import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/constants.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/state/viewport_manager.dart';
import 'package:plotter/src/widgets/overlays/expression_legend.dart';
import 'package:plotter/src/widgets/overlays/coordinate_readout.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';
import 'package:plotter/src/widgets/overlays/help_overlay.dart';
import 'package:plotter/src/widgets/overlays/pinch_zoom_overlay.dart';

import '../support/overlay.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('ExpressionLegend', () {
    testWidgets('renders series entries', (WidgetTester tester) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [
        FunctionSeries(expression: 'sin(x)', label: 'Sine'),
        FunctionSeries(expression: 'cos(x)', label: 'Cosine'),
      ];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
          ),
        ),
      );

      expect(find.text('Sine'), findsOneWidget);
      expect(find.text('Cosine'), findsOneWidget);
    });

    testWidgets('taps series calls onSeriesTap', (WidgetTester tester) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [FunctionSeries(expression: 'sin(x)', label: 'Sine')];
      PlotSeries? tapped;

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (s) => tapped = s,
          ),
        ),
      );

      await tester.tap(find.text('Sine'));
      expect(tapped, equals(series[0]));
    });

    testWidgets('labelBuilder replaces the default Text', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [FunctionSeries(expression: 'sin(x)', label: r'\sin x')];
      final seen = <(PlotSeries, String)>[];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
            labelBuilder: (context, s, label) {
              seen.add((s, label));
              return Text('LATEX:$label', style: const TextStyle());
            },
          ),
        ),
      );

      // The plain label must be gone; the builder's output is in its place.
      expect(find.text(r'\sin x'), findsNothing);
      expect(find.text(r'LATEX:\sin x'), findsOneWidget);
      expect(seen, hasLength(1));
      expect(seen.first.$1, equals(series[0]));
      expect(seen.first.$2, equals(r'\sin x'));
    });

    testWidgets('labelBuilder is invoked per series, preserves tap', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [
        FunctionSeries(expression: 'sin(x)', label: 's'),
        FunctionSeries(expression: 'cos(x)', label: 'c'),
      ];
      PlotSeries? tapped;

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (s) => tapped = s,
            labelBuilder: (_, s, label) => Text('[$label]'),
          ),
        ),
      );

      expect(find.text('[s]'), findsOneWidget);
      expect(find.text('[c]'), findsOneWidget);
      await tester.tap(find.text('[s]'));
      expect(tapped, equals(series[0]));
    });

    testWidgets('hides when LegendStyle.showLegend is false', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(
        theme: PlotTheme.light().copyWith(
          legend: const LegendStyle(showLegend: false),
        ),
      );
      final series = [FunctionSeries(expression: 'sin(x)', label: 'Sine')];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
          ),
        ),
      );

      expect(find.text('Sine'), findsNothing);
    });

    testWidgets('hides series with showInLegend false', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [
        FunctionSeries(
          expression: 'sin(x)',
          label: 'Sine',
          showInLegend: false,
        ),
        FunctionSeries(expression: 'cos(x)', label: 'Cosine'),
      ];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
          ),
        ),
      );

      expect(find.text('Sine'), findsNothing);
      expect(find.text('Cosine'), findsOneWidget);
    });

    testWidgets('shows fallback label when label is null', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [FunctionSeries(expression: 'x^2')];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
          ),
        ),
      );

      expect(find.text('x^2'), findsOneWidget);
    });

    testWidgets('renders a color-scale bar for HeatmapSeries', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [
        HeatmapSeries(
          expression: 'x^2 + y^2',
          minZ: 0,
          maxZ: 10,
          colors: const [Colors.blue, Colors.red],
          label: 'Heat',
        ),
      ];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
          ),
        ),
      );

      // Series label rendered.
      expect(find.text('Heat'), findsOneWidget);
      // Min / max labels for the color scale.
      expect(find.text('0'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('skips color-scale bar when showColorScale: false', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(
        theme: PlotTheme.light().copyWith(
          legend: const LegendStyle(showColorScale: false),
        ),
      );
      final series = [
        HeatmapSeries(expression: 'x', minZ: 0, maxZ: 1, label: 'Heat'),
      ];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
          ),
        ),
      );

      expect(find.text('Heat'), findsOneWidget);
      // Min/max labels NOT rendered.
      expect(find.text('0'), findsNothing);
      expect(find.text('1'), findsNothing);
    });

    testWidgets('shows the range of the sampled frame', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final heatmap = HeatmapSeries(expression: 'x', label: 'Heat');
      final sampled = SampledHeatmapSeries(
        heatmap,
        const SampledGrid(
          [0, 0, 0, 0],
          columns: 2,
          rows: 2,
          x: AxisSpan(-1, 1),
          y: AxisSpan(-1, 1),
        ),
        minZ: -7,
        maxZ: 7,
      );
      final frame = PlotFrame(revision: 0, series: [sampled]);

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: [heatmap],
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
            frame: frame,
          ),
        ),
      );

      expect(find.text('-7'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
    });

    testWidgets(
      'uses default viridis heatmap colors in legend when colors is null',
      (WidgetTester tester) async {
        final config = ResolvedConfig(theme: PlotTheme.dark());
        final series = [
          HeatmapSeries(expression: 'sin(x) + cos(y)', minZ: -2, maxZ: 2),
        ];

        await tester.pumpWidget(
          _wrap(
            ExpressionLegend(
              config: config,
              series: series,
              nonSelectedAlpha: 1.0,
              onSeriesTap: (_) {},
            ),
          ),
        );

        expect(find.text('-2'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);

        final containers = tester.widgetList<Container>(find.byType(Container));
        final bar = containers.firstWhere((c) {
          final dec = c.decoration;
          return dec is BoxDecoration && dec.gradient is LinearGradient;
        });
        final gradient =
            (bar.decoration! as BoxDecoration).gradient! as LinearGradient;
        expect(gradient.colors, equals(PlotConstants.defaultHeatmapColors));
      },
    );

    testWidgets('renders single-color HeatmapSeries legend bar without error', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.dark());
      final series = [
        HeatmapSeries(
          expression: 'x',
          minZ: 0,
          maxZ: 1,
          colors: const [Colors.red],
          label: 'Single',
        ),
      ];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
          ),
        ),
      );

      expect(find.text('Single'), findsOneWidget);
      final containers = tester.widgetList<Container>(find.byType(Container));
      final bar = containers.firstWhere((c) {
        final dec = c.decoration;
        return dec is BoxDecoration && dec.gradient is LinearGradient;
      });
      final gradient =
          (bar.decoration! as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors, equals(const [Colors.red, Colors.red]));
    });

    testWidgets(
      'renders a color-scale bar for VectorFieldSeries with magnitudeColors',
      (WidgetTester tester) async {
        final config = ResolvedConfig(theme: PlotTheme.light());
        final series = [
          VectorFieldSeries(
            dxExpression: 'y',
            dyExpression: '-x',
            magnitudeColors: const [Colors.blue, Colors.red],
            minMagnitude: 0,
            maxMagnitude: 5,
            label: 'Field',
          ),
        ];

        await tester.pumpWidget(
          _wrap(
            ExpressionLegend(
              config: config,
              series: series,
              nonSelectedAlpha: 1.0,
              onSeriesTap: (_) {},
            ),
          ),
        );

        expect(find.text('Field'), findsOneWidget);
        // Static min/max magnitude labels.
        expect(find.text('0'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);
      },
    );

    testWidgets('VectorField legend uses computed magnitude range from frame', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final vf = VectorFieldSeries(
        dxExpression: 'y',
        dyExpression: '-x',
        magnitudeColors: const [Colors.blue, Colors.red],
        label: 'Field',
      );
      final sampled = SampledVectorFieldSeries(
        vf,
        const [
          VectorFieldSample(0, 0, 1, 0, 1),
          VectorFieldSample(1, 1, 0, 1, 5),
        ],
        computedMinMagnitude: 1,
        computedMaxMagnitude: 5,
      );
      final frame = PlotFrame(revision: 0, series: [sampled]);

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: [vf],
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
            frame: frame,
          ),
        ),
      );

      // Computed magnitude labels override static defaults.
      expect(find.text('1'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('VectorField legend skips bar when magnitudeColors is null', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [
        VectorFieldSeries(
          dxExpression: 'y',
          dyExpression: '-x',
          label: 'Field',
        ),
      ];

      await tester.pumpWidget(
        _wrap(
          ExpressionLegend(
            config: config,
            series: series,
            nonSelectedAlpha: 1.0,
            onSeriesTap: (_) {},
          ),
        ),
      );

      expect(find.text('Field'), findsOneWidget);
      // No scale bar — no extra labels.
      expect(find.text('0'), findsNothing);
      expect(find.text('1'), findsNothing);
    });
  });

  group('CoordinateReadout', () {
    testWidgets('shows coordinates when mouse is over', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        theme: PlotTheme.light(),
      );

      await tester.pumpWidget(
        _wrap(
          CoordinateReadout(
            config: config,
            panZoom: const PanZoom(),
            ctx: PlotRenderContext(
              config,
              const PanZoom(),
              const Size(400.0, 300.0),
            ),
            mousePosition: const Offset(200.0, 150.0),
            isMouseOver: true,
          ),
        ),
      );

      expect(find.text('X'), findsOneWidget);
      expect(find.text('Y'), findsOneWidget);
    });

    testWidgets('hides when isMouseOver is false', (WidgetTester tester) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        theme: PlotTheme.light(),
      );

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 400,
            height: 300,
            child: CoordinateReadout(
              config: config,
              panZoom: const PanZoom(),
              ctx: PlotRenderContext(
                config,
                const PanZoom(),
                const Size(400.0, 300.0),
              ),
              mousePosition: const Offset(200.0, 150.0),
              isMouseOver: false,
            ),
          ),
        ),
      );

      // The legend now returns a SizedBox.shrink() instead of an
      // Opacity(opacity: 0) to avoid the GPU-expensive saveLayer in
      // the hidden case.
      expect(find.byType(Opacity), findsNothing);
      expect(find.byType(Container), findsNothing);
    });

    testWidgets('hides when CoordinateReadoutStyle.showReadout is false', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(
        theme: PlotTheme.light().copyWith(
          coordinateReadout: const CoordinateReadoutStyle(showReadout: false),
        ),
      );

      await tester.pumpWidget(
        _wrap(
          CoordinateReadout(
            config: config,
            panZoom: const PanZoom(),
            ctx: PlotRenderContext(
              config,
              const PanZoom(),
              const Size(400.0, 300.0),
            ),
            mousePosition: null,
            isMouseOver: true,
          ),
        ),
      );

      expect(find.text('X'), findsNothing);
      expect(find.text('Y'), findsNothing);
    });

    testWidgets('shows zoom level when not at default', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        theme: PlotTheme.light(),
      );

      await tester.pumpWidget(
        _wrap(
          CoordinateReadout(
            config: config,
            panZoom: const PanZoom(zoom: 2.5),
            ctx: PlotRenderContext(
              config,
              const PanZoom(zoom: 2.5),
              const Size(400.0, 300.0),
            ),
            mousePosition: const Offset(200.0, 150.0),
            isMouseOver: true,
          ),
        ),
      );

      expect(find.text('Z'), findsOneWidget);
    });
  });

  group('ControlDock', () {
    testWidgets('renders zoom buttons when zoom enabled', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());

      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.byIcon(Icons.remove), findsOneWidget);
    });

    testWidgets('hides zoom buttons when zoom is disabled', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(
          enableZoom: false,
          showZoomControls: false,
        ),
      );

      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.add), findsNothing);
      expect(find.byIcon(Icons.remove), findsNothing);
    });

    testWidgets('fires onZoomIn callback when + button tapped', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      var called = false;

      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () => called = true,
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.add));
      expect(called, isTrue);
    });

    testWidgets('fires onToggleHelp callback when help button tapped', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      var called = false;

      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () => called = true,
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.help_outline));
      expect(called, isTrue);
    });

    testWidgets('shows fullscreen exit icon when isFullscreen', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(showFullscreenButton: true),
      );

      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: true,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
    });

    testWidgets('hides help button when showHelpButton is false', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(showHelpButton: false),
      );

      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.help_outline), findsNothing);
    });

    testWidgets('renders custom items when supplied', (
      WidgetTester tester,
    ) async {
      var taps = 0;
      final config = ResolvedConfig(theme: PlotTheme.light());
      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
            customItems: [
              PlotDockItem(
                icon: Icons.favorite,
                onPressed: () => taps++,
                tooltip: 'Like',
              ),
              const PlotDockItem.divider(),
              PlotDockItem(
                icon: Icons.share,
                onPressed: () => taps++,
                tooltip: 'Share',
              ),
            ],
          ),
        ),
      );

      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.byIcon(Icons.share), findsOneWidget);
      // Default items must be hidden when customItems is non-null.
      expect(find.byIcon(Icons.add), findsNothing);
      expect(find.byIcon(Icons.help_outline), findsNothing);

      await tester.tap(find.byIcon(Icons.favorite));
      expect(taps, 1);
    });

    testWidgets('renders nothing when customItems is an empty list', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
            customItems: const [],
          ),
        ),
      );

      // No buttons render at all.
      expect(find.byIcon(Icons.add), findsNothing);
      expect(find.byIcon(Icons.help_outline), findsNothing);
    });

    testWidgets('fullscreen force-appends exit when customItems lacks one', (
      WidgetTester tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      var exited = false;
      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: true,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () => exited = true,
            onToggleHelp: () {},
            customItems: [
              PlotDockItem(
                icon: Icons.favorite,
                onPressed: () {},
                tooltip: 'Like',
              ),
            ],
          ),
        ),
      );

      // The custom item renders, plus the appended exit-fullscreen item —
      // without it the user would be trapped in fullscreen.
      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
      await tester.tap(find.byIcon(Icons.fullscreen_exit));
      expect(exited, isTrue);
    });
  });

  group('HelpOverlay', () {
    testWidgets('close button calls onClose', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      final config = ResolvedConfig(theme: PlotTheme.light());
      var closed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: Stack(
                children: [
                  HelpOverlay(config: config, onClose: () => closed = true),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.close));
      expect(closed, isTrue);
    });
  });

  group('Built-in overlays 200x200 light and dark smoke tests', () {
    testWidgets('all built-in overlays render without overflow at 200x200', (
      WidgetTester tester,
    ) async {
      const size = Size(200, 200);
      final series = [FunctionSeries(expression: 'sin(x)', label: 'sin(x)')];
      final pointer = ValueNotifier<Offset?>(const Offset(80, 80));
      addTearDown(pointer.dispose);
      final viewportManager = ViewportManager(
        config: ResolvedConfig(theme: PlotTheme.light()),
      );
      viewportManager.attach(tester);
      addTearDown(viewportManager.dispose);
      final handler = InteractionHandler.local(viewportManager);
      addTearDown(handler.dispose);
      handler.onScaleStart(
        ScaleStartDetails(
          localFocalPoint: const Offset(100, 100),
          pointerCount: 2,
        ),
        size,
      );

      for (final theme in [PlotTheme.light(), PlotTheme.dark()]) {
        final config = ResolvedConfig(theme: theme);
        const panZoom = PanZoom(zoom: 1.5);
        final ctx = PlotRenderContext(config, panZoom, size);
        final poi = PoiHit(
          point: const SampledPoint(
            x: 0,
            y: 0,
            valid: true,
            poiKind: PoiKind.root,
          ),
          series: series.first,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: size.width,
                height: size.height,
                child: Stack(
                  children: [
                    ControlDock(
                      config: config,
                      panZoom: panZoom,
                      isFullscreen: false,
                      onZoomIn: () {},
                      onZoomOut: () {},
                      onResetView: () {},
                      onFitToData: () {},
                      onToggleFullscreen: () {},
                      onToggleHelp: () {},
                    ),
                    ExpressionLegend(
                      config: config,
                      series: series,
                      selectedSeries: [series.first],
                      nonSelectedAlpha: 0.35,
                      onSeriesTap: (_) {},
                    ),
                    CoordinateReadout(
                      config: config,
                      panZoom: panZoom,
                      ctx: ctx,
                      mousePosition: const Offset(100, 100),
                      isMouseOver: true,
                      snapResult: SnapResult(
                        x: 0,
                        y: 0,
                        pixelDistance: 1,
                        series: series.first,
                      ),
                    ),
                    PoiDetailCard(
                      view: PlotRenderContext(
                        config,
                        const PanZoom(),
                        const Size(400, 300),
                      ),
                      poi: poi,
                      onDismiss: () {},
                    ),
                    HelpOverlay(config: config, onClose: () {}),
                    PinchZoomOverlay(
                      interactionHandler: handler,
                      panZoom: panZoom,
                      style: config.theme.pinchZoomOverlay,
                      canvasSize: size,
                    ),
                    buildOverlay(
                      const ProbeOverlay(),
                      config: config,
                      panZoom: panZoom,
                      size: size,
                      pointer: pointer,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  });
}
