// Coverage-focused contracts for PlotToImage: the successful off-screen
// render path (toUiImage / toPng / toImageProvider), invalid sizes, and
// error propagation from a failing sampler.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

PlotSpec _spec() => PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]);

ResolvedConfig _config() => ResolvedConfig(theme: PlotTheme.light());

PlotSampler _sampler() => SyncExpressionSampler(parser: MathParser());

void main() {
  group('PlotToImage.toUiImage', () {
    test('rejects non-finite and non-positive sizes', () {
      for (final size in <Size>[
        Size.zero,
        const Size(-1, 10),
        const Size(10, -1),
        Size(double.nan, 10),
        const Size(10, double.infinity),
      ]) {
        expect(
          () => PlotToImage.toUiImage(
            spec: _spec(),
            config: _config(),
            panZoom: const PanZoom(),
            sampler: _sampler(),
            size: size,
          ),
          throwsA(isA<ArgumentError>()),
        );
      }
    });

    test('renders a real ui.Image at 1x and 2x device pixel ratio', () async {
      final image = await PlotToImage.toUiImage(
        spec: _spec(),
        config: _config(),
        panZoom: const PanZoom(),
        sampler: _sampler(),
        size: const Size(200, 150),
      );
      addTearDown(image.dispose);
      expect(image.width, 200);
      expect(image.height, 150);

      final scaled = await PlotToImage.toUiImage(
        spec: _spec(),
        config: _config(),
        panZoom: const PanZoom(),
        sampler: _sampler(),
        size: const Size(200, 150),
        devicePixelRatio: 2.0,
      );
      addTearDown(scaled.dispose);
      expect(scaled.width, 400);
      expect(scaled.height, 300);
    });

    test('renders an empty spec and a panned viewport', () async {
      final image = await PlotToImage.toUiImage(
        spec: PlotSpec.empty,
        config: _config(),
        panZoom: const PanZoom(panX: 1, panY: -1, zoom: 2),
        sampler: _sampler(),
        size: const Size(200, 200),
        parameters: const PlotParameters({'a': 3}),
      );
      addTearDown(image.dispose);
      expect(image.width, 200);
      expect(image.height, 200);
    });

    test('surfaces the original sampler error', () async {
      final sampler = _ThrowingSampler(StateError('boom'));
      await expectLater(
        PlotToImage.toUiImage(
          spec: _spec(),
          config: _config(),
          panZoom: const PanZoom(),
          sampler: sampler,
          size: const Size(200, 200),
        ),
        throwsA(isA<StateError>().having((e) => e.message, 'message', 'boom')),
      );
      expect(sampler.calls, 1);
    });

    test(
      'forwards parameters and revision into the sampling request',
      () async {
        final sampler = _CapturingSampler();
        await expectLater(
          PlotToImage.toUiImage(
            spec: _spec(),
            config: _config(),
            panZoom: const PanZoom(),
            sampler: sampler,
            size: const Size(200, 200),
            parameters: const PlotParameters({'k': 7}),
          ),
          throwsA(isA<ArgumentError>()),
        );
        expect(sampler.request!.parameters['k'], 7);
        expect(sampler.request!.revision, 0);
        expect(sampler.request!.size, const Size(200, 200));
      },
    );
  });

  group('PlotToImage.toPng', () {
    test('returns PNG bytes with the canonical signature', () async {
      final bytes = await PlotToImage.toPng(
        spec: _spec(),
        config: _config(),
        panZoom: const PanZoom(),
        sampler: _sampler(),
        size: const Size(200, 150),
      );
      expect(bytes, isNotNull);
      expect(bytes!.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
    });

    test('propagates an invalid size', () async {
      await expectLater(
        PlotToImage.toPng(
          spec: _spec(),
          config: _config(),
          panZoom: const PanZoom(),
          sampler: _sampler(),
          size: const Size(0, 10),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('propagates sampler errors', () async {
      await expectLater(
        PlotToImage.toPng(
          spec: _spec(),
          config: _config(),
          panZoom: const PanZoom(),
          sampler: _ThrowingSampler(ArgumentError('nope')),
          size: const Size(200, 200),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('PlotToImage.toImageProvider', () {
    test('wraps a successfully rendered plot in a MemoryImage', () async {
      final provider = await PlotToImage.toImageProvider(
        spec: _spec(),
        config: _config(),
        panZoom: const PanZoom(),
        sampler: _sampler(),
        size: const Size(200, 150),
      );
      expect(provider, isA<MemoryImage>());
    });

    test('propagates an invalid size', () async {
      await expectLater(
        PlotToImage.toImageProvider(
          spec: _spec(),
          config: _config(),
          panZoom: const PanZoom(),
          sampler: _sampler(),
          size: Size(double.nan, 10),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('propagates sampler errors', () async {
      await expectLater(
        PlotToImage.toImageProvider(
          spec: _spec(),
          config: _config(),
          panZoom: const PanZoom(),
          sampler: _ThrowingSampler(StateError('provider boom')),
          size: const Size(200, 200),
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}

class _ThrowingSampler implements PlotSampler {
  final Object error;
  int calls = 0;
  _ThrowingSampler(this.error);

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) async {
    calls++;
    throw error;
  }
}

class _CapturingSampler implements PlotSampler {
  PlotSampleRequest? request;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) async {
    this.request = request;
    throw ArgumentError('capture-only');
  }
}
