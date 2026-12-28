import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

class StaticImagePage extends StatefulWidget {
  const StaticImagePage({super.key});

  @override
  State<StaticImagePage> createState() => _StaticImagePageState();
}

class _StaticImagePageState extends State<StaticImagePage> {
  final PlotController _controller = PlotController();

  @override
  Widget build(BuildContext context) {
    // All three render paths need the same themed PlotTheme so their
    // painted backgrounds match each other and the surrounding card.
    // PlotTheme.fromThemeData(theme) uses theme.colorScheme.surface, which is
    // what the live Plot and StaticPlot also paint with (they read
    // Theme.of(context) internally). Without this, the off-screen path
    // would fall back to the literal white/zinc950 in PlotTheme.light/
    // dark and disagree with the seeded ColorScheme.fromSeed surface.
    final plotStyle = PlotTheme.fromThemeData(Theme.of(context));

    final spec = PlotSpec(
      series: [
        FunctionSeries(expression: 'sin(x)'),
        FunctionSeries(expression: 'cos(x)', dashPattern: const [8, 5]),
      ],
    );
    const viewport = ViewportSpec(
      xMin: -2 * 3.14159265358979,
      xMax: 2 * 3.14159265358979,
      yMin: -1.5,
      yMax: 1.5,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Static & Image Plots')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _LegendCard(),
              const SizedBox(height: 16),
              _Section(
                title: '1. Plot (interactive)',
                description: 'Full pan/zoom/crosshair/keyboard/dock. Resamples on every change.',
                child: Plot(
                  spec: spec,
                  viewport: viewport,
                  theme: plotStyle,
                  controller: _controller,
                ),
              ),
              _Section(
                title: '2. StaticPlot (no gestures)',
                description: 'Same painter, no signals. Cheapest path to a static frame.',
                child: StaticPlot(
                  spec: spec,
                  viewport: viewport,
                  theme: plotStyle,
                ),
              ),
              _Section(
                title: '3. Image plot (off-screen PNG)',
                description: 'PlotToImage renders to a PNG byte buffer. Best for lists and export.',
                child: _ImagePlotInline(
                  spec: spec,
                  viewport: viewport,
                  size: const Size(800, 300),
                  style: plotStyle,
                ),
              ),
              _Section(
                title: '4. Image for paper',
                description:
                    'With the legend below the plot and PlotTheme.print().',
                child: _ImagePlotInline(
                  spec: spec,
                  viewport: viewport,
                  size: const Size(600, 300),
                  style: PlotTheme.print(),
                  legend: PlotImageLegend.below,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendCard extends StatelessWidget {
  const _LegendCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              'Three render paths, same PlotSpec',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 4),
            Text(
              'Plot renders live into a Canvas. StaticPlot paints once and '
              'never re-samples. PlotToImage renders off-screen to PNG bytes.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String description;
  final Widget child;

  const _Section({
    required this.title,
    required this.description,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(description, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 300,
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _ImagePlotInline extends StatefulWidget {
  final PlotSpec spec;
  final ViewportSpec viewport;
  final Size size;
  final PlotTheme style;
  final PlotImageLegend legend;
  const _ImagePlotInline({
    required this.spec,
    required this.viewport,
    required this.size,
    required this.style,
    this.legend = PlotImageLegend.none,
  });

  @override
  State<_ImagePlotInline> createState() => _ImagePlotInlineState();
}

class _ImagePlotInlineState extends State<_ImagePlotInline> {
  Future<Uint8List?>? _future;

  @override
  void initState() {
    super.initState();
    _future = _render();
  }

  @override
  void didUpdateWidget(covariant _ImagePlotInline old) {
    super.didUpdateWidget(old);
    if (old.spec != widget.spec ||
        old.viewport != widget.viewport ||
        old.style != widget.style) {
      _future = _render();
    }
  }

  Future<Uint8List?> _render() {
    return PlotToImage.toPng(
      spec: widget.spec,
      config: ResolvedConfig(
        viewport: widget.viewport,
        interaction: PlotInteraction.none,
        theme: widget.style,
      ),
      panZoom: const PanZoom(),
      sampler: SyncExpressionSampler(),
      size: widget.size,
      devicePixelRatio: 2,
      legend: widget.legend,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final bytes = snap.data;
        if (bytes == null) {
          return const Center(child: Icon(Icons.error_outline));
        }
        return Image.memory(
          bytes,
          width: widget.size.width,
          height: widget.size.height,
          fit: BoxFit.contain,
          semanticLabel: 'A sine and a cosine curve',
        );
      },
    );
  }
}
