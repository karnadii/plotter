import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show FlutterError;

import 'plot_series.dart';

/// Immutable bundle of [PlotSeries] (and optional [title]) to render.
///
/// `PlotSpec` is the *intent* — the sampler turns it into a
/// [PlotFrame] of concrete render geometry. Equality is by
/// deep `==` on [series] and [title] so identical intent re-uses a
/// cached frame.
///
/// Instances are immutable after construction: never mutate a list after
/// handing it to a spec, because equality/hashCode depend on its contents.
/// Use [PlotSpec.from] when copying from a mutable list.
final class PlotSpec extends Equatable {
  /// `const` constructor. [series] is the list of series to draw and [title]
  /// is the optional chart title rendered above the plot area.
  const PlotSpec({required this.series, this.title});

  /// Creates a spec from [series] (with optional [title]), copying and freezing the list so
  /// later mutations of the caller's list cannot change this [Equatable] value.
  factory PlotSpec.from(List<PlotSeries> series, {String? title}) =>
      PlotSpec(series: List<PlotSeries>.unmodifiable(series), title: title);

  /// The series to render, in legend / draw order.
  final List<PlotSeries> series;

  /// Optional title painted above the plot and exposed to accessibility semantics.
  final String? title;

  /// Returns a copy of this spec with the supplied fields replaced.
  /// Set [clearTitle] to `true` to clear [title].
  PlotSpec copyWith({
    List<PlotSeries>? series,
    String? title,
    bool clearTitle = false,
  }) => PlotSpec(
    series: series == null
        ? this.series
        : List<PlotSeries>.unmodifiable(series),
    title: clearTitle ? null : (title ?? this.title),
  );

  /// Ids that more than one series in this spec carries (empty when every id
  /// is unique). A duplicate makes selection and the legend ambiguous, so
  /// `Plot` and `StaticPlot` assert on it in debug builds.
  List<Object> get duplicateIds {
    final seen = <Object>{};
    final duplicates = <Object>{};
    for (final s in series) {
      final id = s.id;
      if (id != null && !seen.add(id)) duplicates.add(id);
    }
    return duplicates.toList();
  }

  /// Spec with no series; used as a no-op default.
  static const empty = PlotSpec(series: []);

  /// Equatable fields used by `==` / `hashCode`.
  @override
  List<Object?> get props => [series, title];
}

/// Debug-only guard for `Plot` / `StaticPlot`: throws a [FlutterError] when
/// two series share a [PlotSeries.id]. Call inside an `assert`.
bool debugCheckUniquePlotIds(PlotSpec spec) {
  final duplicates = spec.duplicateIds;
  if (duplicates.isEmpty) return true;
  throw FlutterError(
    'PlotSpec has series with duplicate ids: ${duplicates.join(', ')}.\n'
    'A series id must be unique within a spec; selection and the legend '
    'follow it.',
  );
}
