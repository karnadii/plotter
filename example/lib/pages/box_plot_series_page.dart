import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// A statistical box plot example comparing exam scores across five different academic subjects.
///
/// Demonstrates true statistical box plots (min, Q1, median, Q3, max, and outliers)
/// computed from raw score distributions.
class BoxPlotSeriesPage extends StatefulWidget {
  const BoxPlotSeriesPage({super.key});

  @override
  State<BoxPlotSeriesPage> createState() => _BoxPlotSeriesPageState();
}

class _BoxPlotSeriesPageState extends State<BoxPlotSeriesPage> {
  final PlotController _controller = PlotController();

  static final _data = _generateSubjectData();

  @override
  Widget build(BuildContext context) {
    final textStyle =
        Theme.of(context).textTheme.bodySmall
            ?.copyWith(fontWeight: FontWeight.bold) ??
        const TextStyle(fontWeight: FontWeight.bold);

    return DemoScaffold(
      title: 'Box Plot — Statistics',
      formula: 'Distribution of Exam Scores (N=60 per subject)',
      description:
          'Statistical box plots representing student final exam scores. '
          'Whisker wicks extend to the minimum and maximum values within 1.5 * IQR. '
          'Individual points indicate statistical outliers beyond the fences.',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            BoxPlotSeries(
              label: 'Mathematics',
              boxWidth: 0.35,
              boxes: [_data.math],
              style: const SeriesStyle(color: Color(0xFF3B82F6)), // Blue
            ),
            BoxPlotSeries(
              label: 'Physics',
              boxWidth: 0.35,
              boxes: [_data.physics],
              style: const SeriesStyle(color: Color(0xFFEF4444)), // Red
            ),
            BoxPlotSeries(
              label: 'Chemistry',
              boxWidth: 0.35,
              boxes: [_data.chemistry],
              style: const SeriesStyle(color: Color(0xFF10B981)), // Emerald
            ),
            BoxPlotSeries(
              label: 'Literature',
              boxWidth: 0.35,
              boxes: [_data.literature],
              style: const SeriesStyle(color: Color(0xFFF59E0B)), // Amber
            ),
            BoxPlotSeries(
              label: 'History',
              boxWidth: 0.35,
              boxes: [_data.history],
              style: const SeriesStyle(color: Color(0xFF8B5CF6)), // Purple
            ),
          ],
        ),
        viewport: const ViewportSpec(
          xMin: 0.0,
          xMax: 6.0,
          yMin: -10.0,
          yMax: 100.0,
          lockAspectRatio: false,
        ),
        xAxis: const AxisStyle(
          showTickLabels: false,
          title: 'Subject',
          step: 1.0,
        ),
        yAxis: const AxisStyle(title: 'Score (%)', step: 10.0),
        annotations: [
          TextAnnotation(x: 1.0, y: 2.0, text: 'Math', textStyle: textStyle),
          TextAnnotation(x: 2.0, y: 2.0, text: 'Physics', textStyle: textStyle),
          TextAnnotation(
            x: 3.0,
            y: 2.0,
            text: 'Chemistry',
            textStyle: textStyle,
          ),
          TextAnnotation(
            x: 4.0,
            y: 2.0,
            text: 'Literature',
            textStyle: textStyle,
          ),
          TextAnnotation(x: 5.0, y: 2.0, text: 'History', textStyle: textStyle),
        ],
        grid: const CartesianGrid(showMinor: false),
        controller: _controller,
      ),
    );
  }
}

class _SubjectData {
  final BoxPlotItem math;
  final BoxPlotItem physics;
  final BoxPlotItem chemistry;
  final BoxPlotItem literature;
  final BoxPlotItem history;

  const _SubjectData({
    required this.math,
    required this.physics,
    required this.chemistry,
    required this.literature,
    required this.history,
  });
}

/// Helper to compute standard percentiles and fences for a list of scores.
BoxPlotItem _computeBoxPlot(double position, List<double> values) {
  final sorted = List<double>.from(values)..sort();
  final n = sorted.length;

  double percentile(double p) {
    if (n == 0) return 0.0;
    if (n == 1) return sorted.first;
    final pos = p * (n - 1);
    final lower = pos.floor();
    final upper = pos.ceil();
    if (lower == upper) return sorted[lower];
    return sorted[lower] + (pos - lower) * (sorted[upper] - sorted[lower]);
  }

  final q1 = percentile(0.25);
  final median = percentile(0.50);
  final q3 = percentile(0.75);
  final iqr = q3 - q1;

  final lowerFence = q1 - 1.5 * iqr;
  final upperFence = q3 + 1.5 * iqr;

  final nonOutliers = sorted
      .where((v) => v >= lowerFence && v <= upperFence)
      .toList();
  final outliers = sorted
      .where((v) => v < lowerFence || v > upperFence)
      .toList();

  final minVal = nonOutliers.isEmpty ? sorted.first : nonOutliers.first;
  final maxVal = nonOutliers.isEmpty ? sorted.last : nonOutliers.last;

  return BoxPlotItem(
    position: position,
    min: minVal,
    q1: q1,
    median: median,
    q3: q3,
    max: maxVal,
    outliers: outliers,
  );
}

/// Generates reproducible mock exam scores for five academic subjects.
_SubjectData _generateSubjectData() {
  final rng = math.Random(1337); // Seeded for reproducibility

  List<double> generateNormalScores(double mean, double stdDev, int count) {
    double normal() {
      final u1 = 1.0 - rng.nextDouble();
      final u2 = 1.0 - rng.nextDouble();
      return math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2);
    }

    return List.generate(count, (_) {
      return (mean + stdDev * normal()).clamp(0.0, 100.0);
    });
  }

  // Mathematics: moderately difficult, wide variance, some low outliers
  final mathScores = generateNormalScores(68.0, 12.0, 57);
  mathScores.addAll([12.0, 15.0, 19.0]); // low outliers

  // Physics: challenging exam, lower mean, a few high outliers
  final physicsScores = generateNormalScores(58.0, 13.0, 58);
  physicsScores.addAll([97.0, 99.0]); // high outliers

  // Chemistry: normal exam, steady results
  final chemistryScores = generateNormalScores(74.0, 9.0, 60);

  // Literature: higher scores, tighter distribution, a few low outliers
  final literatureScores = generateNormalScores(82.0, 6.0, 57);
  literatureScores.addAll([42.0, 48.0, 52.0]); // low outliers

  // History: normal distribution, one low and one high outlier
  final historyScores = generateNormalScores(76.0, 8.0, 58);
  historyScores.addAll([40.0, 98.0]); // outliers

  return _SubjectData(
    math: _computeBoxPlot(1.0, mathScores),
    physics: _computeBoxPlot(2.0, physicsScores),
    chemistry: _computeBoxPlot(3.0, chemistryScores),
    literature: _computeBoxPlot(4.0, literatureScores),
    history: _computeBoxPlot(5.0, historyScores),
  );
}
