import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'plot_localizations.dart';

/// Gives a plot the texts of the app's languages.
///
/// ```dart sketch
/// MaterialApp(
///   localizationsDelegates: const [
///     PlotLocalizationsDelegate({'id': IndonesianPlot()}),
///     ...GlobalMaterialLocalizations.delegates,
///   ],
///   supportedLocales: const [Locale('en'), Locale('id')],
/// )
/// ```
///
/// A language that isn't in [translations] gets the English texts.
class PlotLocalizationsDelegate
    extends LocalizationsDelegate<PlotLocalizations> {
  /// Offers [translations].
  const PlotLocalizationsDelegate(this.translations);

  /// The texts for each language tag, such as `id`, `pt-BR` or `zh-Hant`.
  ///
  /// The reader's language gets the closest one: `pt-PT` takes `pt-PT` and
  /// otherwise `pt`.
  final Map<String, PlotLocalizations> translations;

  PlotLocalizations? _find(Locale locale) {
    final language = locale.languageCode;
    final script = locale.scriptCode;
    final country = locale.countryCode;
    for (final tag in [
      if (script != null && country != null) '$language-$script-$country',
      if (script != null) '$language-$script',
      if (country != null) '$language-$country',
      language,
    ]) {
      for (final MapEntry(:key, :value) in translations.entries) {
        if (key.replaceAll('_', '-').toLowerCase() == tag.toLowerCase()) {
          return value;
        }
      }
    }
    return null;
  }

  // Every language, in English if need be. Flutter warns about a language that
  // the app offers and one of its delegates doesn't.
  @override
  bool isSupported(Locale locale) => true;

  // Synchronous, so that the app doesn't start with an empty frame.
  @override
  Future<PlotLocalizations> load(Locale locale) =>
      SynchronousFuture(_find(locale) ?? const PlotLocalizations());

  @override
  bool shouldReload(PlotLocalizationsDelegate old) =>
      !mapEquals(translations, old.translations);
}
