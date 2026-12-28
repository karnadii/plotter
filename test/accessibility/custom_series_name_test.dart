// Custom extension types must remain labelable through PlotLocalizations.

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

final class _A11ySeries extends PlotSeries {
  @override
  List<Object?> get props => baseProps;
}

final class _A11yLocalizations extends PlotLocalizations {
  @override
  String seriesKindLabel(PlotSeries series) =>
      series is _A11ySeries ? 'My construction' : super.seriesKindLabel(series);
}

void main() {
  test('host localizations can name a custom series kind', () {
    final localizations = _A11yLocalizations();
    expect(localizations.seriesKindLabel(_A11ySeries()), 'My construction');
    expect(
      localizations.seriesKindLabel(FunctionSeries(expression: 'x')),
      isNot('My construction'),
    );
  });

  test('a kind without a name of its own is counted', () {
    expect(const PlotLocalizations().seriesName(_A11ySeries(), 1), 'Series 2');
    expect(
      _A11yLocalizations().seriesName(_A11ySeries(), 1),
      'My construction 2',
    );
  });
}
