import 'dart:ui';

import 'package:equatable/equatable.dart';

import '../config/viewport_spec.dart';
import '../core/axis_span.dart';
import '../core/enums.dart';
import '../core/plot_conic.dart';
import '../core/plot_geometry.dart';
import '../core/viewport_range.dart';
import '../series/plot_series.dart';
import 'sampled_curve.dart';

part 'sampled_curves_part.dart';
part 'sampled_data_part.dart';
part 'sampled_grids_part.dart';
part 'sampled_series_part.dart';
part 'sampled_shapes_part.dart';

/// Outcome of sampling one or more series for a [PlotFrame].
enum PlotSampleStatus {
  /// Sampling finished and the frame is fully renderable.
  complete,

  /// Some samples succeeded but one or more series are incomplete or skipped.
  partial,

  /// Sampling failed and the frame should not be rendered as sampled data.
  error,
}

/// Why a [PlotFrame] is incomplete, so that an app can show a hint that fits the
/// [cause].
final class PlotFrameDiagnostic extends Equatable {
  /// Wraps a [cause] tag with the human-readable [message]
  /// from the originating sampler. [partialIndices] is the
  /// optional list of series indices that succeeded despite
  /// the failure (when the sampler can pinpoint them).
  const PlotFrameDiagnostic({
    required this.cause,
    required this.message,
    this.partialIndices,
    this.error,
    this.stackTrace,
  });

  /// Typed category for the failure. Routes on this enum; do
  /// not parse [message] for routing decisions.
  final PlotFrameFailureCause cause;

  /// Human-readable detail, usually preserved verbatim from
  /// the engine's exception text. May be the fallback string
  /// `"partial frame"` when the underlying sampler did not
  /// capture a message.
  final String message;

  /// Optional 0-based indices into [PlotFrame.series] that
  /// succeeded despite the failure. Null when the sampler
  /// cannot attribute successes per series index (the common
  /// case today).
  final List<int>? partialIndices;

  /// The original exception when [cause] is
  /// [PlotFrameFailureCause.samplerThrew]; `null` otherwise.
  final Object? error;

  /// Stack trace of [error], when one was captured.
  final StackTrace? stackTrace;

  @override
  List<Object?> get props => [cause, message, partialIndices, error];
}

/// Immutable snapshot of all sampled series for a single render pass.
final class PlotFrame extends Equatable {
  /// Builds a frame from already-sampled [series] with the given [revision] and [status].
  const PlotFrame({
    required this.series,
    required this.revision,
    this.fittedViewport,
    this.status = PlotSampleStatus.complete,
    this.diagnostic,
  });

  /// All series sampled for the current viewport, in declaration order.
  final List<SampledSeries> series;

  /// Viewport bounds used to produce this frame, if auto-fitted from the data.
  final ViewportSpec? fittedViewport;

  /// Aggregate sampling status for this frame.
  final PlotSampleStatus status;

  /// Monotonic counter incremented on every successful re-sample.
  final int revision;

  /// Diagnostic payload describing why [status] is `partial` or
  /// `error`. Null when sampling succeeded cleanly (status is
  /// `complete`).
  final PlotFrameDiagnostic? diagnostic;

  @override
  List<Object?> get props => [
    series,
    fittedViewport,
    status,
    revision,
    diagnostic,
  ];
}
