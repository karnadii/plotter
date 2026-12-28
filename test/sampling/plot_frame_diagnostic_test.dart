// Package-level tests for `PlotFrame.diagnostic` and `PlotFrameDiagnostic`.
//
// When a sampler fails partway through, the
// aggregation boundary used to collapse every failure into
// `PlotSampleStatus.partial` and discard the typed cause. The diagnostic
// payload is what now lets a consumer route on `cause` instead of parsing
// `message`. These tests pin the shape and equatability of that payload
// so a future refactor cannot silently widen or reorder the contract.

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('PlotFrameDiagnostic', () {
    test('construction round-trips all fields', () {
      const diag = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'engine crashed',
        partialIndices: [0, 1, 2],
      );

      expect(diag.cause, PlotFrameFailureCause.engineFault);
      expect(diag.message, 'engine crashed');
      expect(diag.partialIndices, equals(<int>[0, 1, 2]));
    });

    test('partialIndices is optional and defaults to null', () {
      const diag = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.samplerThrew,
        message: 'sampler threw',
      );

      expect(diag.cause, PlotFrameFailureCause.samplerThrew);
      expect(diag.message, 'sampler threw');
      expect(diag.partialIndices, isNull);
    });

    test('equatable: equal when cause, message, partialIndices all match', () {
      const a = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'engine crashed',
        partialIndices: [0, 1, 2],
      );
      const b = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'engine crashed',
        partialIndices: [0, 1, 2],
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('equatable: differs when cause differs', () {
      const a = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'same message',
      );
      const c = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.samplerThrew,
        message: 'same message',
      );

      expect(a, isNot(equals(c)));
    });

    test('equatable: differs when message differs', () {
      const a = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'message A',
      );
      const c = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'message B',
      );

      expect(a, isNot(equals(c)));
    });

    test('equatable: differs when partialIndices differs', () {
      const a = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'engine crashed',
        partialIndices: [0, 1, 2],
      );
      const c = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'engine crashed',
        partialIndices: [0, 1, 3],
      );

      expect(a, isNot(equals(c)));
    });

    test('equatable: differs when partialIndices is null vs present', () {
      const a = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'engine crashed',
      );
      const c = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.engineFault,
        message: 'engine crashed',
        partialIndices: [0],
      );

      expect(a, isNot(equals(c)));
    });
  });

  group('PlotFrame.diagnostic', () {
    test('defaults to null when not provided', () {
      const frame = PlotFrame(
        series: <SampledSeries>[],
        revision: 1,
        status: PlotSampleStatus.complete,
      );

      expect(frame.diagnostic, isNull);
      expect(frame.status, PlotSampleStatus.complete);
    });

    test('round-trips the diagnostic when provided', () {
      const diag = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.rangeDegenerate,
        message: 'tMin == tMax',
        partialIndices: [0],
      );
      const frame = PlotFrame(
        series: <SampledSeries>[],
        revision: 7,
        status: PlotSampleStatus.partial,
        diagnostic: diag,
      );

      expect(frame.diagnostic, isNotNull);
      expect(frame.diagnostic, equals(diag));
      expect(frame.diagnostic!.cause, PlotFrameFailureCause.rangeDegenerate);
      expect(frame.diagnostic!.message, 'tMin == tMax');
      expect(frame.diagnostic!.partialIndices, equals(<int>[0]));
    });

    test('equatable: frames with identical diagnostics are equal', () {
      const diag = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.unknown,
        message: 'fallback',
      );
      const frameA = PlotFrame(
        series: <SampledSeries>[],
        revision: 2,
        status: PlotSampleStatus.error,
        diagnostic: diag,
      );
      const frameB = PlotFrame(
        series: <SampledSeries>[],
        revision: 2,
        status: PlotSampleStatus.error,
        diagnostic: diag,
      );

      expect(frameA, equals(frameB));
      expect(frameA.hashCode, equals(frameB.hashCode));
    });
  });
}
