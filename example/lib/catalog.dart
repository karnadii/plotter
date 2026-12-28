import 'package:material_ui/material_ui.dart';

import 'pages/advanced_animation_page.dart';
import 'pages/animated_series_page.dart';
import 'pages/animation_stress_page.dart';
import 'pages/annotations_page.dart';
import 'pages/bar_chart_series_page.dart';
import 'pages/box_plot_series_page.dart';
import 'pages/calculus_constructions_page.dart';
import 'pages/contour_series_page.dart';
import 'pages/custom_annotation_page.dart';
import 'pages/custom_chrome_page.dart';
import 'pages/custom_dock_overlay_page.dart';
import 'pages/custom_parser_page.dart';
import 'pages/custom_sampler_page.dart';
import 'pages/custom_series_page.dart';
import 'pages/data_series_page.dart';
import 'pages/dependent_geometry_page.dart';
import 'pages/drawing_tools_page.dart';
import 'pages/function_series_page.dart';
import 'pages/heatmap_series_page.dart';
import 'pages/histogram_series_page.dart';
import 'pages/image_series_page.dart';
import 'pages/implicit_interactive_page.dart';
import 'pages/latex_annotations_page.dart';
import 'pages/log_datetime_page.dart';
import 'pages/number_line_series_page.dart';
import 'pages/parametric_series_page.dart';
import 'pages/playground_page.dart';
import 'pages/polar_series_page.dart';
import 'pages/polar_studio_page.dart';
import 'pages/right_y_and_selection_page.dart';
import 'pages/shapes_fills_page.dart';
import 'pages/slope_field_series_page.dart';
import 'pages/static_image_page.dart';
import 'pages/tables_regression_page.dart';
import 'pages/vector_field_series_page.dart';
import 'pages/vector_series_page.dart';

class Demo {
  const Demo(this.title, this.description, this.icon, this.page);

  final String title;
  final String description;
  final IconData icon;
  final Widget page;

  bool matches(String query) =>
      '$title $description'.toLowerCase().contains(query);

  void open(BuildContext context) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }
}

const playground = Demo(
  'Interactive Playground',
  'Edit equations, adjust the grid and export a PNG.',
  Icons.tune,
  PlaygroundPage(),
);

enum Category {
  curves('Curves', 'Curves & calculus', Color(0xff1964C4), [
    Demo(
      'Function Series',
      'Plot a function and explore its roots',
      Icons.functions,
      FunctionSeriesPage(),
    ),
    Demo(
      'Parametric Curves',
      'Trace x and y as a parameter changes',
      Icons.timeline,
      ParametricSeriesPage(),
    ),
    Demo(
      'Polar Curves',
      'Draw curves using radius and angle',
      Icons.donut_large,
      PolarSeriesPage(),
    ),
    Demo(
      'Implicit & Interactive',
      'Drag points on equations and inequalities',
      Icons.gesture,
      ImplicitInteractivePage(),
    ),
    Demo(
      'Number Line',
      'Show intervals and inequalities',
      Icons.linear_scale,
      NumberLineSeriesPage(),
    ),
    Demo(
      'Calculus Lab',
      'Explore derivatives, integrals and tangents',
      Icons.calculate,
      CalculusConstructionsPage(),
    ),
  ]),
  geometry('Geometry', 'Geometry & drawing', Color(0xffA64C18), [
    Demo(
      'Dependent Geometry',
      'Move the vertices of a triangle',
      Icons.polyline,
      DependentGeometryPage(),
    ),
    Demo(
      'Drawing Tools',
      'Sketch and move shapes by hand',
      Icons.draw_outlined,
      DrawingToolsPage(),
    ),
    Demo(
      'Shapes & Fills',
      'Try Bézier curves, rays, arcs and area fills',
      Icons.category,
      ShapesFillsPage(),
    ),
    Demo(
      'Polar Studio',
      'Change angle units and capture points',
      Icons.settings_input_component,
      PolarStudioPage(),
    ),
  ]),
  data('Data', 'Data & statistics', Color(0xff047361), [
    Demo(
      'Polygons & Data',
      'Connect scatter points and fill polygons',
      Icons.scatter_plot,
      DataSeriesPage(),
    ),
    Demo(
      'Bar Chart Series',
      'Compare values across categories',
      Icons.bar_chart,
      BarChartSeriesPage(),
    ),
    Demo(
      'Histogram Series',
      'Group samples into frequency bins',
      Icons.stacked_bar_chart,
      HistogramSeriesPage(),
    ),
    Demo(
      'Box Plot',
      'Compare medians, quartiles and outliers',
      Icons.candlestick_chart,
      BoxPlotSeriesPage(),
    ),
    Demo(
      'Tables & Regression',
      'Fit a line and explore dot plots and tables',
      Icons.auto_awesome,
      TablesRegressionPage(),
    ),
  ]),
  fields('Fields', 'Fields & vectors', Color(0xff7145B3), [
    Demo(
      'Heatmap Series',
      'Map a scalar field to color',
      Icons.map,
      HeatmapSeriesPage(),
    ),
    Demo(
      'Contour Series',
      'Follow lines of equal value',
      Icons.grain,
      ContourSeriesPage(),
    ),
    Demo(
      'Vector Series',
      'Plot individual arrows and vectors',
      Icons.arrow_outward,
      VectorSeriesPage(),
    ),
    Demo(
      'Vector Field',
      'Explore a pendulum’s direction field',
      Icons.multiple_stop,
      VectorFieldSeriesPage(),
    ),
    Demo(
      'ODE Field',
      'Trace solutions through a slope field',
      Icons.waves,
      SlopeFieldSeriesPage(),
    ),
  ]),
  motion('Motion', 'Animation', Color(0xffA83964), [
    Demo(
      'Animated Parameters',
      'Drive a formula with sliders and time',
      Icons.animation,
      AnimatedSeriesPage(),
    ),
    Demo(
      'Advanced Animations',
      'Explore epicycles, orbits and string art',
      Icons.auto_awesome,
      AdvancedAnimationPage(),
    ),
    Demo(
      'Animation Stress Test',
      'Run multiple clocks and moving curves',
      Icons.speed,
      AnimationStressPage(),
    ),
  ]),
  styling('Styling', 'Axes, labels & export', Color(0xff136A8B), [
    Demo(
      'Log & DateTime',
      'Use dates and logarithmic scales',
      Icons.swap_horiz,
      LogDatetimePage(),
    ),
    Demo(
      'Right Y-Axis & Selection',
      'Compare series on two vertical scales',
      Icons.line_axis,
      RightYAndSelectionPage(),
    ),
    Demo(
      'Annotations',
      'Mark points and lines with text',
      Icons.push_pin,
      AnnotationsPage(),
    ),
    Demo(
      'LaTeX Annotations',
      'Typeset formulas on a graph',
      Icons.functions,
      LatexAnnotationsPage(),
    ),
    Demo(
      'Image Series',
      'Place images in graph coordinates',
      Icons.image,
      ImageSeriesPage(),
    ),
    Demo(
      'Static & Image Plots',
      'Render thumbnails and export a PNG',
      Icons.image,
      StaticImagePage(),
    ),
  ]),
  extensions('Extensions', 'Custom renderers & extensions', Color(0xff605347), [
    Demo(
      'Custom Series',
      'Build a triangular wave renderer',
      Icons.extension,
      CustomSeriesPage(),
    ),
    Demo(
      'Custom Parser',
      'Add a sawtooth function to the parser',
      Icons.functions,
      CustomParserPage(),
    ),
    Demo(
      'Custom Sampler',
      'Supply your own samples',
      Icons.input,
      CustomSamplerPage(),
    ),
    Demo(
      'Custom Annotation',
      'Paint a custom annotation',
      Icons.place,
      CustomAnnotationPage(),
    ),
    Demo(
      'Custom Chrome',
      'Replace the grid and tick labels',
      Icons.grid_on,
      CustomChromePage(),
    ),
    Demo(
      'Custom Dock & Overlay',
      'Replace the toolbar and add an overlay',
      Icons.dashboard_customize,
      CustomDockOverlayPage(),
    ),
  ]);

  const Category(this.label, this.heading, this.color, this.demos);
  final String label;
  final String heading;
  final Color color;
  final List<Demo> demos;
}
