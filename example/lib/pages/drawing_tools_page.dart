import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// What the finger does on the canvas.
enum _Mode {
  select('Select', Icons.pan_tool_alt_outlined),
  segment('Segment', Icons.timeline),
  circle('Circle', Icons.circle_outlined),
  curve('Curve', Icons.gesture);

  const _Mode(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Shapes drawn by hand with a [PlotTool]. The plot says where the finger is, on
/// which grid crossing and on which shape; this page decides what that means.
class DrawingToolsPage extends StatefulWidget {
  /// Creates the page.
  const DrawingToolsPage({super.key});

  @override
  State<DrawingToolsPage> createState() => _DrawingToolsPageState();
}

class _DrawingToolsPageState extends State<DrawingToolsPage> {
  final _controller = PlotController();
  var _mode = _Mode.segment;
  var _nextId = 2;
  final _shapes = <ShapeSeries>[
    SegmentSeries(
      start: const PlotPoint.at(-3, -2),
      end: const PlotPoint.at(1, 2),
      id: 0,
    ),
    CircleSeries(
      center: const PlotPoint.at(2, -1),
      radius: '1',
      filled: true,
      id: 1,
    ),
  ];

  /// Where the drag began.
  Offset _from = Offset.zero;

  /// All shapes as they were then, while the drag moves the selected ones.
  List<ShapeSeries>? _before;

  /// The line that the finger has drawn so far, in data coordinates.
  var _line = <Offset>[];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _onDragStart(PlotPointer pointer) {
    _from = pointer.snapped;
    if (_mode == _Mode.select) {
      final hit = pointer.hit?.series;
      if (hit == null) return false; // the plot moves its view
      if (!_controller.isSelected(hit)) _controller.selectSeries([hit]);
      _before = List.of(_shapes);
      return true;
    }
    _line = [];
    setState(() => _shapes.add(_draw(pointer)));
    return true;
  }

  void _onDragUpdate(PlotPointer pointer) => setState(() {
    if (_before case final before?) {
      // From the shapes as they were, so that rounding doesn't add up.
      _transform(PlotTransform.translation(pointer.snapped - _from), before);
    } else {
      _shapes.last = _draw(pointer);
    }
  });

  void _onDragEnd(PlotPointer pointer) {
    if (_before == null) {
      if (_mode == _Mode.curve) setState(_smoothLine);
      _nextId++;
    }
    _before = null;
  }

  /// Puts the selected ones of [shapes] where [transform] takes them.
  void _transform(PlotTransform transform, List<ShapeSeries> shapes) {
    for (final (i, shape) in shapes.indexed) {
      if (_controller.isSelected(shape)) {
        _shapes[i] = shape.transformedBy(transform)! as ShapeSeries;
      }
    }
  }

  void _copy() {
    const beside = PlotTransform.translation(Offset(0.5, -0.5));
    final copies = [
      for (final shape in _shapes)
        if (_controller.isSelected(shape))
          shape.transformedBy(beside, id: _nextId++)! as ShapeSeries,
    ];
    setState(() => _shapes.addAll(copies));
    _controller.selectSeries(copies);
  }

  void _delete() => setState(() => _shapes.removeWhere(_controller.isSelected));

  ShapeSeries _draw(PlotPointer pointer) {
    final to = pointer.snapped;
    return switch (_mode) {
      _Mode.circle => CircleSeries(
        center: PlotPoint.fromOffset(_from),
        // A circle needs a size, also before the finger has moved.
        radius: '${(to - _from).distance.clamp(0.1, double.infinity)}',
        filled: true,
        id: _nextId,
      ),
      _Mode.curve => PolygonSeries(
        vertices: [
          for (final p in _line..add(pointer.world)) PlotPoint.fromOffset(p),
        ],
        closed: false,
        id: _nextId,
      ),
      _ => SegmentSeries(
        start: PlotPoint.fromOffset(_from),
        end: PlotPoint.fromOffset(to),
        id: _nextId,
      ),
    };
  }

  /// Replaces the line that was drawn by a smooth curve that misses it by no more
  /// than a few pixels.
  void _smoothLine() {
    final points = PlotGeometry.smoothCurve([
      for (final p in _line) _controller.worldToCanvas(p),
    ], tolerance: 5);
    _shapes.removeLast();
    if (points.isEmpty) return;
    _shapes.add(
      BezierSeries(
        points: [
          for (final p in points)
            PlotPoint.fromOffset(_controller.canvasToWorld(p)),
        ],
        id: _nextId,
      ),
    );
  }

  /// What can be done with the selected shapes, all at once.
  Widget _actions(List<PlotSeries> selected) {
    final isOff = selected.isEmpty;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('${selected.length} selected'),
        IconButton(
          tooltip: 'Copy',
          icon: const Icon(Icons.copy),
          onPressed: isOff ? null : _copy,
        ),
        IconButton(
          tooltip: 'Mirror in the y axis',
          icon: const Icon(Icons.flip),
          onPressed: isOff
              ? null
              : () => setState(
                  () => _transform(
                    PlotTransform.reflection((Offset.zero, const Offset(0, 1))),
                    _shapes,
                  ),
                ),
        ),
        IconButton(
          tooltip: 'Turn around the origin',
          icon: const Icon(Icons.rotate_left),
          onPressed: isOff
              ? null
              : () => setState(
                  () =>
                      _transform(PlotTransform.rotation(math.pi / 2), _shapes),
                ),
        ),
        IconButton(
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline),
          onPressed: isOff ? null : _delete,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => DemoScaffold(
    title: 'Drawing Tools',
    controller: _controller,
    formula: 'Plot(tool: PlotTool(onDragStart: ..., onDragUpdate: ...))',
    description:
        'Draw a segment or a circle; it snaps to the grid. A curve becomes smooth '
        'when you let go. With Select, tap one or more shapes, or click them with '
        'Shift, and drag them together. Two fingers always zoom.',
    controls: [
      SegmentedButton<_Mode>(
        segments: [
          for (final mode in _Mode.values)
            ButtonSegment(
              value: mode,
              label: Text(mode.label),
              icon: Icon(mode.icon),
            ),
        ],
        selected: {_mode},
        onSelectionChanged: (modes) => setState(() => _mode = modes.single),
      ),
      ValueListenableBuilder(
        valueListenable: _controller.signals.selectedSeries,
        builder: (context, selected, _) => _actions(selected),
      ),
    ],
    plot: Plot(
      controller: _controller,
      spec: PlotSpec(series: List.of(_shapes)),
      viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -4, yMax: 4),
      interaction: const PlotInteraction(enableMultiSelect: true),
      tool: PlotTool(
        onDragStart: _onDragStart,
        onDragUpdate: _onDragUpdate,
        onDragEnd: _onDragEnd,
        snapToMinorGrid: true,
        cursor: _mode == _Mode.select ? null : SystemMouseCursors.precise,
      ),
    ),
  );
}
