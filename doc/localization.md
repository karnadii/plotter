# Localization

Every text of a plot, on the screen and for a screen reader, comes from
`PlotLocalizations`, and so do the numbers and dates. It speaks English. For another
language, extend it and hand it to a `PlotLocalizationsDelegate`:

```dart sketch
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:plotter/plotter.dart';

class IndonesianPlot extends PlotLocalizations {
  const IndonesianPlot();

  @override
  String get decimalSeparator => ',';

  @override
  String get dockZoomIn => 'Perbesar';
  @override
  String get dockZoomOut => 'Perkecil';

  @override
  String poiKindLabel(PoiKind kind) => switch (kind) {
    PoiKind.root => 'Akar',
    PoiKind.yIntercept => 'Titik potong sumbu y',
    PoiKind.intersection => 'Titik potong',
    PoiKind.maximum => 'Maksimum',
    _ => super.poiKindLabel(kind),
  };
}

void main() => runApp(MaterialApp(
  localizationsDelegates: const [
    PlotLocalizationsDelegate({'id': IndonesianPlot()}),
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: const [Locale('en'), Locale('id')],
  home: Scaffold(
    body: Plot(
      spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
    ),
  ),
));
```

The keys are language tags, such as `id`, `pt-BR` or `zh-Hant`, and the reader gets the
closest one. A language without texts of its own, and every text that you leave out,
stays English. Your editor lists all of them: write `@override` in your class and look
at what it offers.

`{'en': MyTexts()}` changes the English texts, for instance to call the points of
interest something else. For one plot alone, put `Localizations.override` with a
`PlotLocalizationsDelegate` around it.

## Numbers

`decimalSeparator` goes into every number that the plot writes: tick labels, the
readout, coordinates, color scales and the values in a `TextSeries`. With a comma, a
semicolon separates the two numbers of a place: `(1,5; -2)`.

For digits of another script, override `localizeNumber` as well:

```dart
class ArabicPlot extends PlotLocalizations {
  const ArabicPlot();

  @override
  String get decimalSeparator => '٫';

  @override
  String localizeNumber(String number) => super
      .localizeNumber(number)
      .replaceAllMapped(RegExp('[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
}
```

Formulas stay as they are, because `1,5*x` isn't what the parser reads. So do the
labels that you write.

## Dates

A date axis writes `2026-03` and `03-18`, which everyone reads the same way. For the
names of months, override `dateTick`, and `fullDate` for the readout and the
coordinates. The package `intl` knows them in every language:

```dart sketch
@override
String dateTick(DateTime date, DateTickUnit unit) => switch (unit) {
  DateTickUnit.month => DateFormat.yMMM('id').format(date),
  DateTickUnit.day => DateFormat.MMMd('id').format(date),
  _ => super.dateTick(date, unit),
};

@override
String fullDate(DateTime date, DateTickUnit unit) =>
    DateFormat.yMMMMd('id').format(date);
```

## Names of series

A series without a label is called by its formula. A shape has none, so the legend
counts: `Circle 3`. The word comes from `seriesKindLabel`, which a screen reader says
before every other name too: "Function: sin(x)". `numberedSeries` puts the word and the
number together, and `seriesName` has the last word on all of it.

## From right to left

In an Arabic or Hebrew app the legend, the readout and the help are mirrored. The axes
aren't, and neither are the keys in the help. Every text has its own direction from its
first letter, so that `-x` stays `-x` and a title in Arabic is right in an English app
as well.

The overlays stay in their corners, because the numbers of the y axis stay on the left.
To mirror them too, give them an `AlignmentDirectional`:

```dart
const theme = PlotTheme(
  legend: LegendStyle(
    position: PlotOverlayPosition.anchored(
      alignment: AlignmentDirectional.topStart,
    ),
  ),
  controlDock: ControlDockStyle(
    position: PlotOverlayPosition.anchored(
      alignment: AlignmentDirectional.topEnd,
    ),
  ),
);
```

## What a screen reader says

These methods make whole sentences, so that you can put the words in the order of the
language:

| Method | In English |
|---|---|
| `plotSemanticsLabel(title:)` | "Plot: Sales" |
| `plotSemanticsRange(axis, min, max)` | "X from -10 to 10" |
| `plotSemanticsValue(view:, seriesLabels:)` | "X from … to 10. Showing 2 series: Function: sin(x), Circle 2." |
| `plotSemanticsSelectedSeries(names)` | "Selected: sin(x).", "Selected 2 series: sin(x), Circle 2." |
| `plotSemanticsSnap(name, coordinates)` | "On sin(x) at (0, 0)." |
| `plotSemanticsPoi(kind, coordinates, name)` | "Root at (1, 0), x - 1" |

In the help, the texts that end in `Action` say what the reader wants ("Zoom in or
out"), and those that end in `Hint` say how to do it ("Pinch").

## In your own overlays

`PlotLocalizations.of(context)` gives you the texts. `plot.view.formatX`, `formatY` and
`formatPoint` write a place the way the plot does, as a date on a date axis:

```dart
class PlaceOverlay extends PlotOverlay {
  const PlaceOverlay();

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) => Align(
    alignment: Alignment.bottomRight,
    child: Text('Home is at ${plot.view.formatPoint(1.5, -2)}'),
  );
}
```

A diagnostic from the controller has a `cause` that you can turn into your own words.
Its `message` is English, for you.

## What stays as it is

The letters `X` and `Y`, the names of keys (`Ctrl`, `Shift`, `Esc`), and the messages of
errors, which are for developers.

## Next

- [Overlays →](overlays.md) — the widgets these strings appear in
