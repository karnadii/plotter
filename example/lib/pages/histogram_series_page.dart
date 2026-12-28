import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

/// Two histogram series overlaid on a shared x-axis: a tall narrow
/// distribution (low variance) and a shorter wide one (high variance).
///
/// The bins are deterministic so the demo is reproducible across
/// reloads — same seed, same chart.
class HistogramSeriesPage extends StatefulWidget {
  const HistogramSeriesPage({super.key});
  @override
  State<HistogramSeriesPage> createState() => _HistogramSeriesPageState();
}

class _HistogramSeriesPageState extends State<HistogramSeriesPage> {
  final PlotController _controller = PlotController();

  static final _tight = _binHistogram(
    seed: 7,
    mean: 0,
    stdDev: 0.6,
    binWidth: 0.25,
    binCount: 500,
  );

  static final _wide = _binHistogram(
    seed: 7,
    mean: 0,
    stdDev: 1.5,
    binWidth: 0.5,
    binCount: 500,
  );

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Histogram Series',
      formula: 'HistogramItem(min, max, height)',
      description:
          'Two deterministic Gaussian samples binned at different widths. '
          'Tight (blue) is std=0.6 with 0.25-wide bins; wide (orange) is '
          'std=1.5 with 0.50-wide bins.',
      controls: const [],
      controller: _controller,
      plot: Plot(
        spec: PlotSpec(
          series: [
            HistogramSeries(
              label: 'Tight (σ=0.6)',
              bins: _tight,
              style: const SeriesStyle(color: Color(0xFF2563EB)),
            ),
            HistogramSeries(
              label: 'Wide (σ=1.5)',
              bins: _wide,
              style: const SeriesStyle(color: Color(0xFFEA580C)),
            ),
          ],
        ),
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: 0,
          yMax: 90,
          lockAspectRatio: false,
        ),
        grid: const CartesianGrid(showMinor: true),
        controller: _controller,
      ),
    );
  }
}

/// Generates [binCount] standard-normal samples and bins them into
/// adjacent [binWidth]-wide bins over the range [-range, +range].
List<HistogramItem> _binHistogram({
  required int seed,
  required double mean,
  required double stdDev,
  required double binWidth,
  required int binCount,
  double range = 5,
}) {
  final rng = math.Random(seed);

  double normal() {
    final u1 = 1.0 - rng.nextDouble();
    final u2 = 1.0 - rng.nextDouble();
    return math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2);
  }

  final samples = List<double>.generate(
    binCount,
    (_) => mean + stdDev * normal(),
  );

  final nBins = (2 * range / binWidth).ceil();
  final counts = List<int>.filled(nBins, 0);
  for (final x in samples) {
    final i = ((x + range) / binWidth).floor();
    if (i >= 0 && i < nBins) counts[i]++;
  }

  return [
    for (var i = 0; i < nBins; i++)
      HistogramItem(
        min: -range + i * binWidth,
        max: -range + (i + 1) * binWidth,
        height: counts[i].toDouble(),
      ),
  ];
}
