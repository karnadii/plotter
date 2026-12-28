import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/plot_number_formatter.dart';
import '../../core/text_direction.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../../style/plot_overlay_position.dart';
import '../drawing/legend_sample.dart';
import '../resolved_config.dart';

/// The legend in a picture of a plot: what the panel on the screen shows, with
/// every series, as a picture can't scroll.
final class LegendPainter {
  /// Lays out the legend of [series] in at most [room]. Dispose it after use.
  ///
  /// It has as few columns as [room] is high enough for, or with [isWide] as many
  /// as it is wide enough for. Where it doesn't fit at all, it is made smaller.
  LegendPainter(
    List<PlotSeries> series,
    this._config, {
    required Size room,
    required bool isWide,
    TextDirection textDirection = TextDirection.ltr,
  }) : _isMirrored = textDirection == TextDirection.rtl {
    final style = _config.theme.legend;
    final listed = series.where((s) => s.showInLegend && s.visible);
    _sampleWidth = legendSampleWidth(listed, style);
    final widest = room.width - _sampleWidth - style.rowSpacing;
    final colors = _config.resolveSeriesColors(series.length);
    final entries = [
      for (final (i, s) in series.indexed)
        if (s.showInLegend && s.visible)
          _Entry(
            s,
            s.style?.color ?? colors[i],
            _text(
              _config.localizations.seriesName(s, i),
              maxWidth: math.max(1, widest),
            ),
            hasScale:
                style.showColorScale &&
                (s is HeatmapSeries ||
                    (s is VectorFieldSeries && s.magnitudeColors != null)),
          ),
    ];
    if (entries.isEmpty || room.isEmpty) return;
    _scale = 0;
    for (var i = 0; i < entries.length && _scale < 1; i++) {
      final columns = _split(entries, isWide ? entries.length - i : i + 1);
      final full = _sizeOf(columns);
      final fit = math.min(room.width / full.width, room.height / full.height);
      if (fit <= _scale) continue;
      _columns = columns;
      _full = full;
      _scale = math.min(1, fit);
    }
  }

  final ResolvedConfig _config;
  final bool _isMirrored;
  late final double _sampleWidth;
  var _columns = const <List<_Entry>>[];
  var _full = Size.zero;
  var _scale = 1.0;

  static const _columnGap = 24.0;
  static const _barHeight = 8.0;

  /// The size of everything; zero when no series is in the legend.
  Size get size => _full * _scale;

  /// Where the legend goes on a plot of [plot], with its panel around it.
  Rect panelOn(Size plot) {
    final style = _config.theme.legend;
    final (alignment, margin) = switch (style.position) {
      AnchoredPosition(:final alignment, :final margin) => (alignment, margin),
      FollowingPosition(:final margin) => (Alignment.topLeft, margin),
    };
    final direction = _isMirrored ? TextDirection.rtl : TextDirection.ltr;
    return alignment
        .resolve(direction)
        .inscribe(
          style.padding.inflateSize(size),
          (_config.padding + margin).deflateRect(Offset.zero & plot),
        );
  }

  /// Paints the panel at [area], and the legend inside its padding.
  void paintPanel(Canvas canvas, Rect area, PlotFrame frame) {
    if (size.isEmpty) return;
    final style = _config.theme.legend;
    final panel = RRect.fromRectAndRadius(
      area,
      Radius.circular(style.borderRadius),
    );
    canvas
      ..drawRRect(
        panel,
        Paint()
          ..color = style.backgroundColor.withValues(
            alpha: style.backgroundColor.a * style.opacity,
          ),
      )
      ..drawRRect(
        panel.deflate(style.borderWidth / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = style.borderWidth
          ..color = style.borderColor,
      );
    paint(canvas, style.padding.deflateRect(area).topLeft, frame);
  }

  /// Paints the legend with its top left corner at [at]. The numbers of a color
  /// scale come from [frame].
  void paint(Canvas canvas, Offset at, PlotFrame frame) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(_scale);
    var left = 0.0;
    for (final column in _isMirrored ? _columns.reversed : _columns) {
      final width = _widthOf(column);
      var top = 0.0;
      for (final entry in column) {
        _paintEntry(canvas, entry, Offset(left, top), width, frame);
        top += _heightOf(entry);
      }
      left += width + _columnGap;
    }
    canvas.restore();
  }

  /// Lets go of the texts.
  void dispose() {
    for (final entry in _columns.expand((column) => column)) {
      entry.name.dispose();
    }
  }

  void _paintEntry(
    Canvas canvas,
    _Entry entry,
    Offset at,
    double width,
    PlotFrame frame,
  ) {
    final style = _config.theme.legend;
    final row = _rowHeightOf(entry);
    // [x] is counted from the side where the reader begins.
    double place(double x, double size) =>
        at.dx + (_isMirrored ? width - x - size : x);
    paintLegendSample(
      canvas,
      Rect.fromLTWH(place(0, _sampleWidth), at.dy, _sampleWidth, row),
      entry.series,
      entry.color,
      style,
      outline: _config.theme.legendTextColor,
    );
    entry.name.paint(
      canvas,
      Offset(
        place(_sampleWidth + style.rowSpacing, entry.name.width),
        at.dy + (row - entry.name.height) / 2,
      ),
    );
    if (!entry.hasScale) return;
    if (legendScaleOf(entry.series, frame) case final scale?) {
      final bar = Rect.fromLTWH(
        place(0, legendScaleWidth),
        at.dy + row + 2,
        legendScaleWidth,
        _barHeight,
      );
      _paintScale(canvas, bar, scale);
    }
  }

  /// The least is on the left, like on the axis.
  void _paintScale(Canvas canvas, Rect bar, LegendColorScale scale) {
    final shape = RRect.fromRectAndRadius(bar, const Radius.circular(3));
    canvas
      ..drawRRect(
        shape,
        Paint()
          ..shader = LinearGradient(colors: scale.colors).createShader(bar),
      )
      ..drawRRect(
        shape.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _config.theme.legend.borderColor,
      );
    final [least, most] = [
      for (final value in [scale.min, scale.max])
        _text(
          _config.localizations.localizeNumber(
            PlotNumberFormatter.format(value),
          ),
          fontSize: _numberSize,
          maxWidth: legendScaleWidth / 2,
        ),
    ];
    least.paint(canvas, bar.bottomLeft + const Offset(0, 2));
    most.paint(canvas, bar.bottomRight + Offset(-most.width, 2));
    least.dispose();
    most.dispose();
  }

  static const _numberSize = 10.0;

  TextPainter _text(String text, {double? fontSize, required double maxWidth}) {
    final style = _config.theme.legend.textStyle;
    return TextPainter(
      text: TextSpan(
        text: text,
        style: _config.textStyle(
          style: fontSize == null
              ? style
              : (style ?? const TextStyle()).copyWith(fontSize: fontSize),
          color: _config.theme.legendTextColor,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: textDirectionOf(text),
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
  }

  /// [entries] in [count] columns of about the same length, one after the other.
  static List<List<_Entry>> _split(List<_Entry> entries, int count) {
    final length = (entries.length / count).ceil();
    return [
      for (var i = 0; i < entries.length; i += length)
        entries.sublist(i, math.min(i + length, entries.length)),
    ];
  }

  Size _sizeOf(List<List<_Entry>> columns) => Size(
    columns.fold(
      _columnGap * (columns.length - 1),
      (sum, column) => sum + _widthOf(column),
    ),
    columns.fold(0, (most, column) {
      final height = column.fold(0.0, (sum, entry) => sum + _heightOf(entry));
      return math.max(most, height);
    }),
  );

  double _widthOf(List<_Entry> column) => column.fold(0, (widest, entry) {
    final row =
        _sampleWidth + _config.theme.legend.rowSpacing + entry.name.width;
    return math.max(
      widest,
      entry.hasScale ? math.max(row, legendScaleWidth) : row,
    );
  });

  double _rowHeightOf(_Entry entry) =>
      math.max(entry.name.height, _config.theme.legend.swatchSize) +
      2 * _config.theme.legend.rowVerticalPadding;

  double _heightOf(_Entry entry) =>
      _rowHeightOf(entry) +
      (entry.hasScale ? _barHeight + _numbersHeight + 8 : 0);

  late final double _numbersHeight = () {
    final number = _text(
      '0',
      fontSize: _numberSize,
      maxWidth: legendScaleWidth,
    );
    final height = number.height;
    number.dispose();
    return height;
  }();
}

final class _Entry {
  _Entry(this.series, this.color, this.name, {required this.hasScale});

  final PlotSeries series;
  final Color color;
  final TextPainter name;
  final bool hasScale;
}
