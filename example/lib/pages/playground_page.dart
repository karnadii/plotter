import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../downloader.dart';

part 'playground_models_part.dart';
part 'playground_export_part.dart';
part 'playground_shell_part.dart';
part 'playground_settings_panels_part.dart';
part 'playground_interaction_panels_part.dart';

enum _Panel { equations, settings }

enum _PlaygroundGridKind { cartesian, polar, dots, isometric }

class PlaygroundPage extends StatefulWidget {
  const PlaygroundPage({super.key});

  @override
  State<PlaygroundPage> createState() => _PlaygroundPageState();
}

class _PlaygroundPageState extends State<PlaygroundPage> {
  final PlotController _controller = PlotController();
  final List<_ExpressionItem> _expressionItems = [
    _ExpressionItem(text: 'x*sin(x)'),
  ];

  late final TextEditingController _xMinCtrl;
  late final TextEditingController _xMaxCtrl;
  late final TextEditingController _yMinCtrl;
  late final TextEditingController _yMaxCtrl;
  late final TextEditingController _xLabelCtrl;
  late final TextEditingController _xStepCtrl;
  late final TextEditingController _yLabelCtrl;
  late final TextEditingController _yStepCtrl;
  late final TextEditingController _rightYMinCtrl;
  late final TextEditingController _rightYMaxCtrl;
  late final TextEditingController _rightYLabelCtrl;

  /// Bridge for sibling part extensions: [State.setState] is `@protected`
  /// and may only be called from an instance member of a [State] subclass.
  void _setState(void Function() fn) => setState(fn);
  @override
  void initState() {
    super.initState();
    _xMinCtrl = TextEditingController(text: _xMin.toString());
    _xMaxCtrl = TextEditingController(text: _xMax.toString());
    _yMinCtrl = TextEditingController(text: _yMin.toString());
    _yMaxCtrl = TextEditingController(text: _yMax.toString());
    _xLabelCtrl = TextEditingController(text: _xLabel);
    _xStepCtrl = TextEditingController(text: _xStep?.toString() ?? '');
    _yLabelCtrl = TextEditingController(text: _yLabel);
    _yStepCtrl = TextEditingController(text: _yStep?.toString() ?? '');
    _rightYMinCtrl = TextEditingController(text: _rightYMin.toString());
    _rightYMaxCtrl = TextEditingController(text: _rightYMax.toString());
    _rightYLabelCtrl = TextEditingController(text: _rightYLabel);
    // `signals` is valid before the plot exists, so subscribe right away.
    _controller.signals.panZoom.addListener(_onViewportChanged);
  }

  void _onViewportChanged() {
    if (!mounted || !_controller.isAttached) return;
    final b = _controller.renderedBounds;
    // Update the UI textfields to reflect the true pan/zoom boundaries.
    _xMinCtrl.text = b.xMin.toStringAsFixed(2);
    _xMaxCtrl.text = b.xMax.toStringAsFixed(2);
    _yMinCtrl.text = b.yMin.toStringAsFixed(2);
    _yMaxCtrl.text = b.yMax.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _controller.signals.panZoom.removeListener(_onViewportChanged);
    _controller.dispose();
    _xMinCtrl.dispose();
    _xMaxCtrl.dispose();
    _yMinCtrl.dispose();
    _yMaxCtrl.dispose();
    _xLabelCtrl.dispose();
    _xStepCtrl.dispose();
    _yLabelCtrl.dispose();
    _yStepCtrl.dispose();
    _rightYMinCtrl.dispose();
    _rightYMaxCtrl.dispose();
    _rightYLabelCtrl.dispose();
    for (final item in _expressionItems) {
      item.dispose();
    }
    for (final item in _annotations) {
      item.dispose();
    }
    for (final item in _draggablePoints) {
      item.dispose();
    }
    super.dispose();
  }

  _Panel? _compactPanel;
  bool _showLeftPanel = true;
  bool _showRightPanel = true;

  // Grid Config States
  _PlaygroundGridKind _gridType = _PlaygroundGridKind.cartesian;
  bool _showGrid = true;
  bool _showMinorGrid = true;
  bool _showSubMinorGrid = false;
  int _polarRadialLineCount = 12;
  bool _showPolarRadiusLabels = true;
  PlotLineStyle _gridLineStyle = PlotLineStyle.solid;
  double _gridDotRadius = 1.0;
  double _isometricMajorSpacing = 0.0;
  double _isometricAngleDegrees = 30.0;

  // Viewport States
  double _xMin = -10.0;
  double _xMax = 10.0;
  double _yMin = -10.0;
  double _yMax = 10.0;
  bool _lockAspectRatio = false;

  // Axis Config States
  String _xLabel = 'x';
  String _yLabel = 'y';
  double? _xStep;
  double? _yStep;
  bool _showXAxis = true;
  bool _showYAxis = true;
  bool _showXTickLabels = true;
  bool _showYTickLabels = true;
  bool _useXPiLabels = false;
  bool _useYPiLabels = false;
  ArrowDirection _xArrows = ArrowDirection.none;
  ArrowDirection _yArrows = ArrowDirection.none;
  PlotLineStyle _xAxisLineStyle = PlotLineStyle.solid;
  PlotLineStyle _yAxisLineStyle = PlotLineStyle.solid;
  PlotLineStyle _rightYAxisLineStyle = PlotLineStyle.solid;
  AxisSpineExtent _xSpineExtent = AxisSpineExtent.full;
  AxisSpineExtent _ySpineExtent = AxisSpineExtent.full;
  ArrowHeadStyle _xArrowHead = ArrowHeadStyle.triangle;
  ArrowHeadStyle _yArrowHead = ArrowHeadStyle.triangle;
  bool _xShowMinorTicks = false;
  bool _yShowMinorTicks = false;

  // Scale Config States
  ScaleType _xScale = ScaleType.linear;
  ScaleType _yScale = ScaleType.linear;
  AxisType _xAxisType = AxisType.numerical;
  AxisType _yAxisType = AxisType.numerical;
  AngleUnit _angleUnit = AngleUnit.radians;

  // PlotInteraction States
  bool _enablePan = true;
  bool _enableZoom = true;
  bool _enableZoomToRect = true;
  bool _enableKeyboard = true;
  bool _enableCrosshair = true;
  bool _enableSnapToCurve = true;
  bool _enableSnapToGrid = false;
  bool _enableInterestPoints = false;
  bool _enableScrollZoom = true;
  bool _showZoomControls = true;
  bool _showFullscreenButton = true;
  bool _showHelpButton = true;
  bool _showTangentOnSnap = false;
  bool _deferSeriesUpdateDuringPan = false;
  bool _autofocus = false;
  bool _unboundedPan = true;
  bool _unboundedZoom = true;
  double _minZoom = 0.1;
  double _maxZoom = 50.0;
  bool _autoFit = false;

  // Axis text size states.
  double _xAxisLabelFontSize = 12;
  double _xAxisTickFontSize = 10;
  double _yAxisLabelFontSize = 12;
  double _yAxisTickFontSize = 10;

  // Right Y-Axis states
  bool _showRightAxis = false;
  double _rightYMin = -10.0;
  double _rightYMax = 10.0;
  String _rightYLabel = '';
  bool _showRightAxisLabels = true;

  // Annotations
  final List<_AnnotationItem> _annotations = [];

  // Draggable points
  final List<_DraggableItem> _draggablePoints = [];

  // Local theme override for the playground body. Independent of
  // the app-wide themeMode (set in PlotDemoApp) so the user can
  // preview light vs dark without leaving the page.
  ThemeMode _themeMode = ThemeMode.system;
  List<PlotSeries> _buildSeries() {
    final list = <PlotSeries>[];
    for (var i = 0; i < _expressionItems.length; i++) {
      final item = _expressionItems[i];
      final exprText = item.controller.text.trim();
      if (exprText.isNotEmpty && item.isVisible) {
        list.add(FunctionSeries(expression: exprText, label: exprText));
      }
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final inherited = Theme.of(context);
    final overridden = _resolveTheme(inherited);
    return Theme(
      data: overridden,
      child: Builder(builder: (context) => _buildContent(Theme.of(context))),
    );
  }
}
