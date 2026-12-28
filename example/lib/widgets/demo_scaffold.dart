import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../downloader.dart';

/// Shared header, graph, scrollable controls and PNG export.
class DemoScaffold extends StatefulWidget {
  final String title;
  final String? formula;
  final String? description;
  final Widget plot;
  final List<Widget> controls;
  final PlotController controller;

  const DemoScaffold({
    super.key,
    required this.title,
    required this.controller,
    required this.plot,
    this.formula,
    this.description,
    this.controls = const [],
  });

  @override
  State<DemoScaffold> createState() => _DemoScaffoldState();
}

class _DemoScaffoldState extends State<DemoScaffold> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Export PNG',
            icon: const Icon(Icons.download),
            onPressed: _exportPng,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: LayoutBuilder(
            builder: (context, box) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.formula != null || widget.description != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight * .25),
                    child: SingleChildScrollView(
                      child: _HeaderCard(
                        formula: widget.formula,
                        description: widget.description,
                      ),
                    ),
                  ),
                if (widget.formula != null || widget.description != null)
                  const SizedBox(height: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        color: theme.colorScheme.surface,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: widget.plot,
                    ),
                  ),
                ),
                if (widget.controls.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight * .35),
                    child: SingleChildScrollView(
                      child: _ControlsCard(children: widget.controls),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _exportPng() async {
    try {
      final bytes = await widget.controller.toPng(
        devicePixelRatio: 2,
        legend: PlotImageLegend.below,
      );
      if (bytes == null || !mounted) return;
      final name = 'plot_${DateTime.now().millisecondsSinceEpoch}.png';
      final ok = await downloadImage(bytes, name);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ok ? 'Saved as $name' : 'Download failed')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Export error: $e')));
    }
  }
}

/// Header card: optional monospace formula (in the primary color) +
/// optional description. Every example page renders the same shape.
class _HeaderCard extends StatelessWidget {
  final String? formula;
  final String? description;

  const _HeaderCard({this.formula, this.description});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            if (formula != null)
              Text(
                formula!,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontFamily: 'monospace',
                  color: theme.colorScheme.primary,
                ),
              ),
            if (description != null) ...[
              const SizedBox(height: 4),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ControlsCard extends StatelessWidget {
  final List<Widget> children;

  const _ControlsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
