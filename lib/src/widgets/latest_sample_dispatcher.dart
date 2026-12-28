import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../frame/plot_frame.dart';
import '../sampling/plot_sampler.dart';

/// Receives an accepted frame and describes where its dispatch originated.
typedef PlotFrameCallback = void Function(
  PlotFrame frame, {
  required bool synchronous,
  required bool dispatchedInBuild,
});

/// Bounds async sampling to one active request and one latest pending request.
///
/// Quick parameter changes replace [_pending] instead of starting overlapping
/// work. The active result may still be displayed, which keeps motion visible
/// while the latest request waits for the sampler slot.
final class LatestSampleDispatcher {
  /// Creates a dispatcher with callbacks owned by the rendering widget.
  LatestSampleDispatcher({
    required this.onFrame,
    required this.onError,
    required this.onContractViolation,
  });

  /// Applies a revision-validated frame.
  final PlotFrameCallback onFrame;

  /// Reports an error from the latest request when no replacement is pending.
  final void Function(
    Object error,
    StackTrace stackTrace, {
    required bool dispatchedInBuild,
  })
  onError;

  /// Reports a sampler that returned a frame for the wrong revision.
  final void Function(PlotSampleRequest request, PlotFrame frame)
  onContractViolation;

  _SampleJob? _active;
  _SampleJob? _pending;
  var _generation = 0;
  var _disposed = false;

  /// Hidden-input generation used by widget request signatures.
  int get generation => _generation;

  /// Enqueues [request], replacing any older request waiting behind active work.
  void submit({
    required PlotSampler sampler,
    required PlotSampleRequest request,
    required bool dispatchedInBuild,
  }) {
    if (_disposed) return;
    final job = _SampleJob(
      sampler: sampler,
      request: request,
      generation: _generation,
      dispatchedInBuild: dispatchedInBuild,
    );
    if (_active != null) {
      // Timeline events are debug-only telemetry. In release they cost an
      // arguments map plus event bookkeeping on every coalesced frame.
      if (kDebugMode) {
        developer.Timeline.instantSync(
          'plot.sample.coalesce',
          arguments: <String, Object>{
            'phase': request.phase.name,
            'revision': request.revision,
            'replacedPending': _pending != null,
          },
        );
      }
      _pending = job.copyWith(dispatchedInBuild: false);
      return;
    }
    _start(job);
  }

  /// Invalidates hidden sampler input that is not represented by the request.
  ///
  /// The active future cannot be cancelled once it has entered the backend, so
  /// its result is ignored and the widget submits one replacement request.
  void invalidate() {
    if (_disposed) return;
    _generation++;
    _pending = null;
  }

  /// Prevents future callbacks and drops pending work.
  void dispose() {
    _disposed = true;
    _generation++;
    _pending = null;
  }

  void _start(_SampleJob job) {
    if (_disposed) return;
    if (kDebugMode) {
      developer.Timeline.instantSync(
        'plot.sample.dispatch',
        arguments: <String, Object>{
          'phase': job.request.phase.name,
          'revision': job.request.revision,
          'series': job.request.spec.series.length,
        },
      );
    }
    final stopwatch = Stopwatch()..start();
    final Future<PlotFrame> future;
    try {
      future = job.sampler.sample(job.request);
    } on Object catch (error, stackTrace) {
      stopwatch.stop();
      _reportError(
        job,
        error,
        stackTrace,
        dispatchedInBuild: job.dispatchedInBuild,
      );
      _startPending();
      return;
    }
    if (future is SynchronousFuture<PlotFrame>) {
      late PlotFrame frame;
      future.then((value) {
        frame = value;
        return value;
      });
      stopwatch.stop();
      _recordCompletion(job, stopwatch.elapsedMicroseconds, synchronous: true);
      _accept(job, frame, synchronous: true);
      _startPending();
      return;
    }

    _active = job;
    unawaited(_await(job, future, stopwatch));
  }

  Future<void> _await(
    _SampleJob job,
    Future<PlotFrame> future,
    Stopwatch stopwatch,
  ) async {
    try {
      final frame = await future;
      stopwatch.stop();
      _recordCompletion(job, stopwatch.elapsedMicroseconds, synchronous: false);
      _accept(job, frame, synchronous: false);
    } on Object catch (error, stackTrace) {
      _reportError(job, error, stackTrace, dispatchedInBuild: false);
    } finally {
      if (identical(_active, job)) _active = null;
      _startPending();
    }
  }

  void _reportError(
    _SampleJob job,
    Object error,
    StackTrace stackTrace, {
    required bool dispatchedInBuild,
  }) {
    if (!_disposed && job.generation == _generation && _pending == null) {
      onError(error, stackTrace, dispatchedInBuild: dispatchedInBuild);
    }
  }

  void _recordCompletion(
    _SampleJob job,
    int elapsedMicroseconds, {
    required bool synchronous,
  }) {
    if (kDebugMode) {
      developer.Timeline.instantSync(
        'plot.sample.complete',
        arguments: <String, Object>{
          'phase': job.request.phase.name,
          'revision': job.request.revision,
          'elapsedUs': elapsedMicroseconds,
          'synchronous': synchronous,
        },
      );
    }
  }

  void _accept(_SampleJob job, PlotFrame frame, {required bool synchronous}) {
    if (_disposed || job.generation != _generation) return;
    if (frame.revision != job.request.revision) {
      onContractViolation(job.request, frame);
      return;
    }
    onFrame(
      frame,
      synchronous: synchronous,
      dispatchedInBuild: job.dispatchedInBuild,
    );
  }

  void _startPending() {
    if (_disposed || _active != null) return;
    final pending = _pending;
    _pending = null;
    if (pending != null) _start(pending);
  }
}

final class _SampleJob {
  const _SampleJob({
    required this.sampler,
    required this.request,
    required this.generation,
    required this.dispatchedInBuild,
  });

  final PlotSampler sampler;
  final PlotSampleRequest request;
  final int generation;
  final bool dispatchedInBuild;

  _SampleJob copyWith({required bool dispatchedInBuild}) => _SampleJob(
    sampler: sampler,
    request: request,
    generation: generation,
    dispatchedInBuild: dispatchedInBuild,
  );
}
