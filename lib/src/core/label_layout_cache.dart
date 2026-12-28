import 'package:material_ui/material_ui.dart';

import 'text_direction.dart';

/// LRU cache of laid-out [TextPainter]s for axis tick labels, keyed on
/// `(label text, style, text scaler, text align)`.
///
/// Chrome repaints (pan / zoom / resize) re-run the label renderers for
/// mostly-unchanged tick strings; laying out text dominates that cost.
/// Cached painters are returned ready-to-paint and must be treated as
/// immutable by callers — read `width` / `height` and draw, never mutate.
class LabelLayoutCache {
  /// [maxEntries] bounds the cache so long pan sessions over many zoom
  /// levels cannot grow the map without limit. Tick labels are tiny; the
  /// default 512 entries cover any realistic viewport churn.
  LabelLayoutCache({int maxEntries = _defaultMaxEntries})
    : _maxEntries = maxEntries;

  /// Shared process-wide instance used by the chrome renderers.
  static final LabelLayoutCache instance = LabelLayoutCache();

  static const int _defaultMaxEntries = 512;

  final int _maxEntries;

  final Map<(String, TextStyle, TextScaler, TextAlign), TextPainter> _entries =
      {};

  /// Returns a laid-out [TextPainter] for [text] rendered in [style],
  /// reusing a cached instance when available (and refreshing its LRU
  /// recency). [textScaler] participates in the key: the same string at
  /// different font scales lays out to different sizes, so sharing an
  /// entry across scalers would serve stale sizes after a font-scale
  /// change. [textAlign] also participates in the key: it changes how
  /// *multi-line* text is laid out inside the painter, so two callers
  /// aligning the same text differently must not share an entry. Both
  /// current call sites use the defaults ([TextScaler.noScaling],
  /// [TextAlign.start], matching the labels' unscaled rendering); pass the
  /// ambient scaler here if label rendering ever becomes scale-aware.
  ///
  /// The direction comes from the text itself, see [textDirectionOf]: a number
  /// reads the same in every app.
  TextPainter acquire(
    String text,
    TextStyle style, {
    TextScaler textScaler = TextScaler.noScaling,
    TextAlign textAlign = TextAlign.start,
  }) {
    final key = (text, style, textScaler, textAlign);
    final cached = _entries.remove(key);
    if (cached != null) {
      _entries[key] = cached;
      return cached;
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirectionOf(text),
      textScaler: textScaler,
      textAlign: textAlign,
    )..layout();
    if (_entries.length >= _maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    _entries[key] = painter;
    return painter;
  }

  /// Every text in the cache with its layout. Exposed for tests.
  Map<String, TextPainter> get layouts => {
    for (final MapEntry(key: (text, _, _, _), :value) in _entries.entries)
      text: value,
  };

  /// Drops every cached layout. Exposed for tests.
  void clear() => _entries.clear();
}
