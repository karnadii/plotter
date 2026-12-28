import 'package:flutter/widgets.dart';

import '../config/axis_style.dart';
import '../frame/plot_frame.dart';
import '../frame/poi_hit.dart';
import '../l10n/plot_localizations.dart';
import '../rendering/plot_render_context.dart';
import '../series/plot_series.dart';
import '../series/snap_result.dart';

/// What a screen reader says about a plot, in the words of [PlotLocalizations].
final class PlotSpeech {
  /// The words for [ctx], the view that the plot shows.
  PlotSpeech(BuildContext context, this.ctx)
    : loc = PlotLocalizations.of(context);

  /// The words.
  final PlotLocalizations loc;

  /// The view.
  final PlotRenderContext ctx;

  /// The name of the plot.
  String get label => loc.plotSemanticsLabel(title: ctx.config.title);

  /// The part of the plane that is in view.
  String get view {
    final config = ctx.config;
    final x = ctx.xRange;
    final y = ctx.yRange;
    return [
      _range(config.xAxis, 'X', ctx.formatX(x.min), ctx.formatX(x.max)),
      _range(config.yAxis, 'Y', ctx.formatY(y.min), ctx.formatY(y.max)),
    ].join(', ');
  }

  String _range(AxisStyle axis, String letter, String min, String max) {
    final title = axis.title;
    final name = title == null || title.isEmpty ? letter : title;
    return loc.plotSemanticsRange(name, min, max);
  }

  /// Everything about the plot: the view, its series, the [selected] ones and
  /// the place on a curve that the mouse is at.
  String value({
    required PlotFrame? frame,
    List<PlotSeries> selected = const [],
    SnapResult? snap,
  }) {
    final series = [...?frame?.series.map((sampled) => sampled.source)];
    String nameIn(PlotSeries one) {
      var index = series.indexWhere((s) => identical(s, one));
      if (index < 0) index = series.indexWhere(one.sameSeriesAs);
      return loc.seriesName(one, index < 0 ? 0 : index);
    }

    return [
      loc.plotSemanticsValue(
        view: view,
        seriesLabels: [
          for (final (i, s) in series.indexed)
            if (s.visible) _nameWithKind(s, i),
        ],
      ),
      if (selected.isNotEmpty)
        loc.plotSemanticsSelectedSeries([...selected.map(nameIn)]),
      if (snap != null)
        loc.plotSemanticsSnap(
          nameIn(snap.series),
          ctx.formatPoint(snap.x, snap.y, side: snap.series.yAxis),
        ),
    ].join(' ');
  }

  /// What is said when [hit] is selected, or nothing when it has no kind.
  String? poi(PoiHit hit, List<PlotSeries> series) {
    final kind = hit.point.poiKind;
    if (kind == null) return null;
    final index = series.indexWhere(hit.series.sameSeriesAs);
    return loc.plotSemanticsPoi(
      loc.poiKindLabel(kind),
      ctx.formatPoint(hit.point.x, hit.point.y, side: hit.series.yAxis),
      loc.seriesName(hit.series, index < 0 ? 0 : index),
    );
  }

  /// The kind comes first, so that a circle is not taken for a curve. A name
  /// that is only counted, as in `Circle 3`, says its kind already.
  String _nameWithKind(PlotSeries series, int index) {
    final name = loc.seriesName(series, index);
    final isCounted =
        series.label == null && series.defaultLabel(index) == null;
    return isCounted ? name : '${loc.seriesKindLabel(series)}: $name';
  }
}
