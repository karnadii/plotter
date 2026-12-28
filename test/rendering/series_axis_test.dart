import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

const _size = Size(300, 240);
const _color = Color(0xFFD02090);

final Map<String, PlotSeries Function(YAxisSide side)> _series = {
  'function': (a) => FunctionSeries(expression: '3*sin(x)', yAxis: a),
  'parametric': (a) => ParametricSeries(
    xExpression: '4*cos(t)',
    yExpression: '3*sin(2*t)',
    yAxis: a,
  ),
  'polar': (a) => PolarSeries(rExpression: '3', yAxis: a),
  'polar points': (a) => PolarSeries.points(
    points: [for (var i = 0; i < 12; i++) math.Point(i * math.pi / 6, 3)],
    yAxis: a,
  ),
  'implicit': (a) => ImplicitSeries(expression: 'x^2+y^2=9', yAxis: a),
  'inequality': (a) => ImplicitSeries(expression: 'y>x^2-3', yAxis: a),
  'data': (a) => DataSeries(
    data: const [Offset(-3, -2), Offset(0, 1), Offset(3, 2)],
    yAxis: a,
  ),
  'point': (a) => PointSeries(position: PlotPoint.at(2, 2), yAxis: a),
  'text': (a) =>
      TextSeries(text: 'text', position: PlotPoint.at(2, 2), yAxis: a),
  'vector field': (a) =>
      VectorFieldSeries(dxExpression: 'y', dyExpression: '-x', yAxis: a),
  'slope field': (a) => SlopeFieldSeries(
    expression: 'x-y',
    initialConditions: const [Offset(0, 1)],
    yAxis: a,
  ),
  'contour': (a) =>
      ContourSeries(expression: 'x^2+y^2', levels: const [4], yAxis: a),
  'heatmap': (a) => HeatmapSeries(
    expression: 'x*y',
    colors: const [_color, Color(0xFF103040)],
    yAxis: a,
  ),
  'region': (a) => RegionBetweenSeries(
    upperExpression: 'x/2+2',
    lowerExpression: 'x/2-1',
    yAxis: a,
  ),
  'segment': (a) => SegmentSeries(
    start: PlotPoint.at(-3, -2),
    end: PlotPoint.at(3, 2),
    yAxis: a,
  ),
  'line': (a) => LineSeries(
    point1: PlotPoint.at(-3, -2),
    point2: PlotPoint.at(3, 2),
    yAxis: a,
  ),
  'ray': (a) => RaySeries(
    origin: PlotPoint.at(-3, -2),
    through: PlotPoint.at(3, 2),
    yAxis: a,
  ),
  'circle': (a) =>
      CircleSeries(center: PlotPoint.at(1, 1), radius: '2', yAxis: a),
  'ellipse': (a) => EllipseSeries(
    center: PlotPoint.at(1, 1),
    radiusX: '3',
    radiusY: '2',
    yAxis: a,
  ),
  'rectangle': (a) => RectangleSeries(
    center: PlotPoint.at(1, 1),
    width: '3',
    height: '2',
    yAxis: a,
  ),
  'conic': (a) => ConicSeries(a: '1', e: '-1', yAxis: a),
  'arc': (a) => ArcSeries(
    center: PlotPoint.at(0, 0),
    radius: '3',
    startAngle: '0',
    endAngle: '2',
    yAxis: a,
  ),
  'polygon': (a) => PolygonSeries(
    vertices: [PlotPoint.at(-2, -2), PlotPoint.at(3, -1), PlotPoint.at(1, 3)],
    yAxis: a,
  ),
  'Bézier curve': (a) => BezierSeries(
    points: [PlotPoint.at(-3, -2), PlotPoint.at(0, 4), PlotPoint.at(3, -2)],
    degree: 2,
    yAxis: a,
  ),
  'angle': (a) => AngleSeries(
    point1: PlotPoint.at(3, 0),
    vertex: PlotPoint.at(0, 0),
    point2: PlotPoint.at(1, 3),
    radius: '1',
    yAxis: a,
  ),
  'bars': (a) => BarChartSeries(
    bars: const [
      BarChartItem(position: -2, length: 3),
      BarChartItem(position: 2, length: -2),
    ],
    yAxis: a,
  ),
  'regression': (a) => RegressionSeries(
    data: const [Offset(-3, -2), Offset(0, 1), Offset(3, 2)],
    showResiduals: true,
    yAxis: a,
  ),
};

/// How many pixels of a 300x240 plot changed when [series] was added.
Future<int> _inkOf(PlotSeries series) async {
  final config = ResolvedConfig(
    viewport: ViewportSpec(
      xMin: -5,
      xMax: 5,
      // The left axis looks at a part of the plane that is empty.
      yMin: series.yAxis == YAxisSide.right ? 1000 : -4,
      yMax: series.yAxis == YAxisSide.right ? 2000 : 4,
      lockAspectRatio: false,
    ),
    rightYAxis: const SecondaryAxisSpec(yMin: -4, yMax: 4),
  );
  Future<ByteData> paint(List<PlotSeries> all) async {
    final image = await PlotToImage.toUiImage(
      spec: PlotSpec(series: all),
      config: config,
      panZoom: const PanZoom(),
      sampler: SyncExpressionSampler(),
      size: _size,
    );
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  }

  final without = await paint(const []);
  final with_ = await paint([series]);
  var changed = 0;
  for (var i = 0; i < with_.lengthInBytes; i += 4) {
    if (with_.getUint32(i) != without.getUint32(i)) changed++;
  }
  return changed;
}

void main() {
  for (final MapEntry(key: name, value: build) in _series.entries) {
    testWidgets('$name draws the same on either Y axis', (tester) async {
      await tester.runAsync(() async {
        final left = await _inkOf(build(YAxisSide.left));
        final right = await _inkOf(build(YAxisSide.right));
        expect(left, greaterThan(20));
        expect(right, closeTo(left, left * 0.05 + 10));
      });
    });
  }
}
