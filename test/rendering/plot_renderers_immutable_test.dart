import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

class _Renderer extends SeriesRenderer {
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries series,
    Color color,
  ) {}
}

void main() {
  test('renderer overrides are immutable snapshots', () {
    final renderer = _Renderer();
    final source = <Type, SeriesRenderer>{PointSeries: renderer};
    final registry = PlotRenderers(series: source);
    final hash = registry.hashCode;
    source.clear();
    expect(registry.series[PointSeries], same(renderer));
    expect(registry.hashCode, hash);
    expect(registry.series.clear, throwsUnsupportedError);
    final changed = registry.withSeries<FunctionSeries>(_Renderer());
    expect(changed.series.clear, throwsUnsupportedError);
    expect(registry.series, hasLength(1));
    expect(changed.series, hasLength(2));
  });

  test('annotation registration cannot diverge from its equality token', () {
    void paint(
      Canvas canvas,
      PlotRenderContext context,
      PointAnnotation mark,
    ) {}
    final registry = PlotRenderers().withAnnotation<PointAnnotation>(paint);
    final hash = registry.hashCode;
    expect(registry.annotations.clear, throwsUnsupportedError);
    final other = PlotRenderers().withAnnotation<PointAnnotation>(paint);
    expect(registry, other);
    expect(registry.hashCode, hash);
    expect(registry.annotations.containsKey(PointAnnotation), isTrue);
  });

  test('copied model infrastructure cannot be mutated in place', () {
    final values = {'a': 1.0};
    final params = PlotParameters.from(values);
    values['a'] = 2;
    expect(params['a'], 1);
    expect(() => params.values['a'] = 3, throwsUnsupportedError);
    expect(
      () => params.withValue('b', 2).values.clear(),
      throwsUnsupportedError,
    );
    expect(
      () => params.withValues({'b': 3}).values.clear(),
      throwsUnsupportedError,
    );

    final series = <PlotSeries>[];
    final spec = PlotSpec.from(series);
    series.add(FunctionSeries(expression: 'x'));
    expect(spec.series, isEmpty);
    expect(spec.series.clear, throwsUnsupportedError);
    final copied = spec.copyWith(series: series);
    series.clear();
    expect(copied.series, hasLength(1));
    expect(copied.series.clear, throwsUnsupportedError);
  });
}
