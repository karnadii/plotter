import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// What [PlotToImage] does when the sampler fails: the caller gets its error,
/// never a `StateError` from a second `endRecording()` call.
///
/// `picture_test.dart` looks at the pictures themselves.
void main() {
  group('PlotToImage error path', () {
    test(
      'export receives the canonical engine on its render context',
      () async {
        final sampler = _CapturingSampler();
        await expectLater(
          PlotToImage.toUiImage(
            spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
            config: ResolvedConfig(),
            panZoom: const PanZoom(),
            sampler: sampler,
            size: const Size(400, 300),
          ),
          throwsA(isA<ArgumentError>()),
        );
        expect(sampler.request?.config.chromeConfig, PlotChromeConfig.standard);
      },
    );

    test('failing sampler surfaces original error, not StateError', () async {
      final sampler = _ThrowingSampler(ArgumentError('sampler boom'));
      await expectLater(
        PlotToImage.toUiImage(
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
          config: ResolvedConfig(theme: PlotTheme.light()),
          panZoom: const PanZoom(),
          sampler: sampler,
          size: const Size(400, 300),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}

class _ThrowingSampler implements PlotSampler {
  final Object error;
  _ThrowingSampler(this.error);

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) async => throw error;
}

/// Keeps the request and stops there.
class _CapturingSampler implements PlotSampler {
  PlotSampleRequest? request;

  @override
  Future<PlotFrame> sample(PlotSampleRequest r) async {
    request = r;
    throw ArgumentError('capture-only sampler');
  }
}
