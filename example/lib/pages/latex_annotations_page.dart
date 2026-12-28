import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class LatexAnnotationsPage extends StatefulWidget {
  const LatexAnnotationsPage({super.key});

  @override
  State<LatexAnnotationsPage> createState() => _LatexAnnotationsPageState();
}

class _LatexAnnotationsPageState extends State<LatexAnnotationsPage> {
  final PlotController _controller = PlotController();
  Color _color = Colors.indigo;
  bool _showHalo = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final haloColor = cs.surface;

    final series = [
      FunctionSeries(
        expression: 'sin(x) / x',
        color: cs.primary,
        lineWidth: 2.5,
        label: r'\frac{\sin x}{x}',
      ),
      FunctionSeries(
        expression: 'cos(x)',
        color: cs.tertiary,
        lineWidth: 2.5,
        label: r'\cos x',
      ),
      // TextSeries that opts into the widget path with `widgetOverlay`.
      // The widget itself comes from `Plot.textSeriesBuilder` below —
      // same host-glue as `latexBuilder`. Rendered at the world position
      // from `xExpression` / `yExpression`; `textAlign` is honored
      // automatically via `Align`. It stands beside the
      // peak, clear of the legend, the toolbar and the limit annotation.
      TextSeries(
        text: r'f(x) = \frac{\sin x}{x}',
        position: PlotPoint('2.4', '1.2'),
        fontSize: 18,
        textAlign: TextAlign.left,
        offset: Offset.zero,
        showInLegend: false,
        widgetOverlay: true,
      ),
    ];

    final annotations = [
      LatexAnnotation(
        x: 0,
        y: 1,
        latex: r'\lim_{x \to 0} \frac{\sin x}{x} = 1',
        offset: const Offset(8, -8),
        fontSize: 18,
        haloColor: _showHalo ? haloColor : null,
      ),
      LatexAnnotation(
        x: 3.14159,
        y: 0,
        latex: r'\pi',
        offset: const Offset(8, 8),
        fontSize: 20,
        haloColor: _showHalo ? haloColor : null,
      ),
      LatexAnnotation(
        x: -3.14159,
        y: 0,
        latex: r'-\pi',
        offset: const Offset(-32, 8),
        fontSize: 20,
        haloColor: _showHalo ? haloColor : null,
      ),
      LatexAnnotation(
        x: 0,
        y: 0,
        latex: r'O',
        offset: const Offset(-12, 12),
        fontSize: 16,
        haloColor: _showHalo ? haloColor : null,
      ),
    ];

    final spec = PlotSpec(series: series);

    return DemoScaffold(
      title: 'LaTeX Annotations',
      controller: _controller,
      formula: r'sin(x) / x',
      description:
          'LaTeX labels placed at world coordinates. Plug any renderer into '
          'Plot.latexBuilder — this demo uses flutter_math_fork (pure Dart, '
          'no WebView). Toggle the halo to see how a glyph-level stroke keeps '
          'the labels readable when they cross a curve or grid line.',
      controls: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Halo (matches TextAnnotation)'),
          subtitle: const Text(
            'Stroke every glyph with the plot background so it stays '
            'readable when it crosses data.',
          ),
          value: _showHalo,
          onChanged: (v) => setState(() => _showHalo = v),
        ),
        const Divider(height: 24),
        Text('Annotation color', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final c in const [
              Colors.indigo,
              Colors.deepPurple,
              Colors.teal,
              Colors.orange,
            ])
              ChoiceChip(
                label: Text(_swatchName(c)),
                avatar: CircleAvatar(backgroundColor: c, radius: 8),
                selected: _color == c,
                onSelected: (_) => setState(() => _color = c),
              ),
          ],
        ),
      ],
      plot: Plot(
        spec: spec,
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -0.5,
          yMax: 1.4,
        ),
        grid: const CartesianGrid(showMinor: true),
        controller: _controller,
        annotations: annotations,
        latexBuilder: (context, a) => _Formula(
          latex: a.latex,
          fontSize: a.fontSize,
          color: a.color ?? _color,
          haloColor: a.haloColor,
          haloWidth: a.haloWidth,
        ),
        legendLabelBuilder: (context, s, label) => _Formula(
          latex: label,
          fontSize: 13,
          color: _color,
          haloColor: _showHalo ? haloColor : null,
          haloWidth: 2.0,
        ),
        textSeriesBuilder: (context, s) => _Formula(
          latex: s.text,
          fontSize: s.fontSize,
          color: cs.primary,
          haloColor: _showHalo ? haloColor : null,
          haloWidth: 3.0,
        ),
      ),
    );
  }

  String _swatchName(Color c) => switch (c) {
    Colors.indigo => 'Indigo',
    Colors.deepPurple => 'Purple',
    Colors.teal => 'Teal',
    Colors.orange => 'Orange',
    _ => c.toARGB32().toRadixString(16),
  };
}

/// A formula with an optional halo around its glyphs.
class _Formula extends StatelessWidget {
  const _Formula({
    required this.latex,
    required this.fontSize,
    required this.color,
    this.haloColor,
    this.haloWidth = 2,
  });

  final String latex;
  final double fontSize;
  final Color color;
  final Color? haloColor;
  final double haloWidth;

  @override
  Widget build(BuildContext context) {
    final formula = _tex(color);
    final haloColor = this.haloColor;
    if (haloColor == null) return formula;
    // The halo is the same formula with thicker strokes, behind the real one.
    return Stack(
      children: [
        ExcludeSemantics(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.dilate(
              radiusX: haloWidth,
              radiusY: haloWidth,
            ),
            child: _tex(haloColor),
          ),
        ),
        formula,
      ],
    );
  }

  Widget _tex(Color color) => Math.tex(
    latex,
    textStyle: TextStyle(fontSize: fontSize, color: color),
  );
}
