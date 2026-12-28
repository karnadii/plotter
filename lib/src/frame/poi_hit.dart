import 'package:equatable/equatable.dart';

import 'sampled_curve.dart';
import '../series/plot_series.dart';

/// A successful point-of-interest tap result, paired with the
/// series it belongs to.
///
/// Returned by `PlotPainterUtils.findPoiHit` and exposed through
/// `PlotController.signals.activePoi`. The [PoiDetailCardOverlay]
/// reads it from the `activePoi` signal.
///
/// Equality is by value — series plus the POI's world coordinates and
/// kind — so a hit stays equal to its counterpart from a later resample
/// even though [SampledPoint] itself has no value equality. This keeps
/// tap-to-toggle-off and label de-duplication working across resamples.
final class PoiHit extends Equatable {
  /// `const` constructor. [point] must have a non-null `poiKind`.
  const PoiHit({required this.point, required this.series});

  /// The sampled point that was tapped. Always has a non-null
  /// [SampledPoint.poiKind] (the hit path filters those out).
  final SampledPoint point;

  /// The series the POI belongs to. Used by callers to highlight
  /// or follow up with a series-specific action (e.g. "show
  /// expression for this curve").
  final PlotSeries series;

  @override
  List<Object?> get props => [series, point.x, point.y, point.poiKind];
}
