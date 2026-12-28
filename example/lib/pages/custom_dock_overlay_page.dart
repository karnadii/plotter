import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class CustomDockOverlayPage extends StatefulWidget {
  const CustomDockOverlayPage({super.key});

  @override
  State<CustomDockOverlayPage> createState() => _CustomDockOverlayPageState();
}

class _CustomDockOverlayPageState extends State<CustomDockOverlayPage> {
  final PlotController _controller = PlotController();
  final _overlay = const _ZoomBadgeOverlay();
  int _exportCount = 0;
  String? _lastStatus;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final series = [
      FunctionSeries(
        expression: 'sin(x) * exp(-0.1 * x)',
        color: cs.primary,
        lineWidth: 2.5,
        label: 'Decaying sinusoid',
      ),
    ];

    final spec = PlotSpec(series: series);

    return DemoScaffold(
      title: 'Custom Dock & Overlays',
      controller: _controller,
      formula: 'dockItems + overlays',
      description:
          'Replaces the default dock with three custom buttons '
          'and renders a zoom badge in the corner.',
      controls: [
        Text('Custom dock', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        const Text('• Reset — re-fit the viewport.'),
        const Text('• Center — snap to origin.'),
        const Text('• Export — save the current view as PNG.'),
        if (_lastStatus != null) ...[
          const SizedBox(height: 12),
          Text(_lastStatus!, style: Theme.of(context).textTheme.bodySmall),
        ],
        const Divider(height: 24),
        Text('Custom overlay', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        const Text(
          'A small badge in the bottom-left that shows the current zoom '
          'level. Implemented as a PlotOverlay subclass.',
        ),
      ],
      plot: Plot(
        spec: spec,
        viewport: const ViewportSpec(xMin: 0, xMax: 30, yMin: -1.2, yMax: 1.2),
        grid: const CartesianGrid(showMinor: true),
        controller: _controller,
        dockItems: [
          PlotDockItem(
            icon: Icons.center_focus_strong,
            tooltip: 'Center on origin',
            onPressed: () {
              _controller.mutatePanZoom(
                (_) => const PanZoom(panX: 0, panY: 0, zoom: 1),
              );
              setState(() => _lastStatus = 'Centered at origin');
            },
          ),
          PlotDockItem(
            icon: Icons.refresh,
            tooltip: 'Reset viewport',
            onPressed: () {
              _controller.resetViewport();
              setState(() => _lastStatus = 'Reset to original viewport');
            },
          ),
          PlotDockItem.divider(),
          PlotDockItem(
            icon: Icons.download,
            tooltip: 'Export PNG from dock',
            onPressed: () async {
              final bytes = await _controller.toPng(
                devicePixelRatio: 2,
                legend: PlotImageLegend.below,
              );
              setState(() {
                _exportCount += 1;
                _lastStatus = bytes == null
                    ? 'Export failed'
                    : 'Exported PNG #$_exportCount (${bytes.length} bytes)';
              });
            },
          ),
        ],
        overlays: [_overlay],
      ),
    );
  }
}

/// A PlotOverlay that draws a small zoom badge in the bottom-left.
class _ZoomBadgeOverlay extends PlotOverlay {
  const _ZoomBadgeOverlay();

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) {
    final theme = Theme.of(context);
    // The coordinate trace sits at bottom-left by default; position
    // above it (48px clears the trace row + padding) so they don't
    // overlap.
    return Positioned(
      bottom: 48,
      left: 12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Text(
          'zoom ${plot.panZoom.zoom.toStringAsFixed(2)}×',
          style: theme.textTheme.labelSmall?.copyWith(fontFamily: 'monospace'),
        ),
      ),
    );
  }
}
