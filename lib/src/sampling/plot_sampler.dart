import 'dart:ui' show Size;

import '../rendering/resolved_config.dart';
import '../rendering/pan_zoom.dart';
import '../frame/plot_frame.dart';
import '../series/plot_parameters.dart';
import '../series/plot_spec.dart';

/// Strategy that samples a [PlotSpec] for a given viewport into a [PlotFrame]
/// of series polylines ready for rendering.
abstract interface class PlotSampler {
  /// Asynchronously samples [request] and returns the resulting renderable
  /// [PlotFrame].
  Future<PlotFrame> sample(PlotSampleRequest request);
}

/// Sampling quality requested by a plot consumer.
///
/// [interactive] is a progressive frame produced while parameters are moving.
/// [settled] is the authoritative full-quality frame after motion stops.
enum PlotSamplingPhase {
  /// A progressive frame produced while parameters are changing.
  interactive,

  /// The authoritative full-quality frame produced after motion stops.
  settled,
}

/// Input describing one sampling pass: which spec to sample, against which
/// resolved config and viewport, at which canvas size and revision.
final class PlotSampleRequest {
  /// Creates a sampling request. [parameters] defaults to [PlotParameters.empty].
  const PlotSampleRequest({
    required this.spec,
    required this.config,
    required this.panZoom,
    required this.size,
    required this.revision,
    this.parameters = PlotParameters.empty,
    this.phase = PlotSamplingPhase.settled,
  });

  /// The plot definition (series, annotations) to sample.
  final PlotSpec spec;

  /// Fully resolved style + interaction config active for this pass.
  final ResolvedConfig config;

  /// Current viewport (pan/zoom/scale state).
  final PanZoom panZoom;

  /// Canvas size, in logical pixels, the frame is being sampled for.
  final Size size;

  /// Named scalar parameter bindings active for this pass.
  final PlotParameters parameters;

  /// Whether this is a moving preview or the authoritative settled frame.
  final PlotSamplingPhase phase;

  /// Monotonic revision counter; bump to invalidate cached sampling outputs.
  final int revision;
}
