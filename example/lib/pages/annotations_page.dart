import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class AnnotationsPage extends StatefulWidget {
  const AnnotationsPage({super.key});

  @override
  State<AnnotationsPage> createState() => _AnnotationsPageState();
}

class _AnnotationsPageState extends State<AnnotationsPage> {
  final PlotController _controller = PlotController();
  bool _showAnnotations = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final series = [
      FunctionSeries(
        expression: 'sin(x) * cos(x * 0.5)',
        color: cs.primary,
        lineWidth: 2.5,
        label: 'sin(x)·cos(x/2)',
      ),
    ];

    final List<PlotAnnotation> annotations = [
      PointAnnotation(
        x: 1.0,
        y: 0.85,
        radius: 8,
        color: cs.error,
        label: 'Local max',
        labelStyle: TextStyle(color: cs.onSurface, fontSize: 11),
      ),
      VerticalLineAnnotation(
        x: 1.0,
        color: cs.error,
        lineWidth: 1.0,
        dashPattern: const [3, 3],
        label: 'x = 1',
        labelStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 10),
      ),
      HorizontalLineAnnotation(y: 0, color: cs.outline, lineWidth: 1.0),
      TextAnnotation(
        x: -2.5,
        y: 0.9,
        text: 'zero crossing',
        color: cs.onSurfaceVariant,
        textStyle: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 12,
          fontStyle: FontStyle.italic,
        ),
      ),
    ];

    final spec = PlotSpec(series: series);

    return DemoScaffold(
      title: 'Annotations',
      controller: _controller,
      formula: 'PointAnnotation · VerticalLine · HorizontalLine · Text',
      description:
          'Markers drawn on top of the data. They pan and zoom with the plot. '
          'Toggle visibility to compare.',
      controls: [
        Text('Reference markers', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        ...annotations.map(
          (a) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Icon(_iconFor(a), size: 16, color: a.color ?? cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_labelFor(a), style: theme.textTheme.bodySmall),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 24),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show annotations'),
          value: _showAnnotations,
          onChanged: (v) => setState(() => _showAnnotations = v),
        ),
      ],
      plot: Plot(
        spec: spec,
        annotations: _showAnnotations ? annotations : const [],
        viewport: const ViewportSpec(
          xMin: -6 * 3.14159265358979,
          xMax: 6 * 3.14159265358979,
          yMin: -1.5,
          yMax: 1.5,
        ),
        grid: const CartesianGrid(showMinor: true),
        controller: _controller,
      ),
    );
  }

  IconData _iconFor(PlotAnnotation a) => switch (a) {
    PointAnnotation _ => Icons.circle,
    VerticalLineAnnotation _ => Icons.vertical_align_center,
    HorizontalLineAnnotation _ => Icons.horizontal_rule,
    TextAnnotation _ => Icons.text_fields,
    LatexAnnotation _ => Icons.functions,
    _ => Icons.label,
  };

  String _labelFor(PlotAnnotation a) => switch (a) {
    PointAnnotation p =>
      'Point at (${p.x.toStringAsFixed(1)}, ${p.y.toStringAsFixed(1)})'
          '${p.label == null ? '' : ' — ${p.label}'}',
    VerticalLineAnnotation v =>
      'Vertical line x=${v.x.toStringAsFixed(1)}${v.dashPattern != null ? ' (dashed)' : ''}',
    HorizontalLineAnnotation h => 'Horizontal line y=${h.y.toStringAsFixed(1)}',
    TextAnnotation t =>
      'Text "${t.text}" at (${t.x.toStringAsFixed(1)}, '
          '${t.y.toStringAsFixed(1)})',
    LatexAnnotation l =>
      'LaTeX "${l.latex}" at (${l.x.toStringAsFixed(1)}, '
          '${l.y.toStringAsFixed(1)})',
    _ => 'Custom annotation',
  };
}
