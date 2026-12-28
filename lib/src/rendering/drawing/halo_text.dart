import 'package:material_ui/material_ui.dart';

/// One cached halo layout, tied to the source painter it was derived from.
final class _HaloEntry {
  _HaloEntry({
    required this.painter,
    required this.span,
    required this.width,
    required this.haloColor,
    required this.strokeWidth,
    required this.textAlign,
    required this.textScaler,
    required this.textDirection,
    required this.maxLines,
    required this.ellipsis,
    required this.widthBasis,
    required this.heightBehavior,
  });

  final TextPainter painter;
  final InlineSpan span;
  final double width;
  final Color haloColor;
  final double strokeWidth;
  final TextAlign textAlign;
  final TextScaler textScaler;
  final TextDirection? textDirection;
  final int? maxLines;
  final String? ellipsis;
  final TextWidthBasis widthBasis;
  final TextHeightBehavior? heightBehavior;

  bool matches(TextPainter p, Color color, double stroke) =>
      identical(span, p.text) &&
      width == p.width &&
      haloColor == color &&
      strokeWidth == stroke &&
      textAlign == p.textAlign &&
      textScaler == p.textScaler &&
      textDirection == p.textDirection &&
      maxLines == p.maxLines &&
      ellipsis == p.ellipsis &&
      widthBasis == p.textWidthBasis &&
      heightBehavior == p.textHeightBehavior;
}

/// Weakly keyed by the source painter: tick-label painters come from
/// [LabelLayoutCache] and live across frames, so their halo layout is built
/// once and reused on every pan/zoom repaint. One-off painters (annotations,
/// tooltips) simply take the miss path and are collected with their source.
final Expando<_HaloEntry> _haloCache = Expando<_HaloEntry>('halo layouts');

/// Paints [textPainter] at [offset] with a contrasting [haloColor]
/// stroke behind it for readability on busy backgrounds.
///
/// The halo is a second, stroke-styled layout of the same text. Laying it out
/// per call doubled the text cost of every label on every chrome repaint, so
/// the layout is cached against [textPainter] (see [_haloCache]). Callers must
/// not mutate a painter they pass here after painting it, the same contract
/// [LabelLayoutCache] already imposes.
void paintTextWithHalo(
  Canvas canvas,
  TextPainter textPainter,
  Offset offset,
  Color haloColor, {
  double strokeWidth = 3.0,
}) {
  final span = textPainter.text;
  if (span == null || span.toPlainText().isEmpty) {
    textPainter.paint(canvas, offset);
    return;
  }

  var entry = _haloCache[textPainter];
  if (entry == null || !entry.matches(textPainter, haloColor, strokeWidth)) {
    final strokePaint = Paint()
      ..color = haloColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round;
    final halo = TextPainter(
      text: _copySpanWithForeground(span, strokePaint),
      textDirection: textPainter.textDirection,
      textAlign: textPainter.textAlign,
      textScaler: textPainter.textScaler,
      maxLines: textPainter.maxLines,
      ellipsis: textPainter.ellipsis,
      textWidthBasis: textPainter.textWidthBasis,
      textHeightBehavior: textPainter.textHeightBehavior,
    )..layout(minWidth: textPainter.width, maxWidth: textPainter.width);
    entry = _HaloEntry(
      painter: halo,
      span: span,
      width: textPainter.width,
      haloColor: haloColor,
      strokeWidth: strokeWidth,
      textAlign: textPainter.textAlign,
      textScaler: textPainter.textScaler,
      textDirection: textPainter.textDirection,
      maxLines: textPainter.maxLines,
      ellipsis: textPainter.ellipsis,
      widthBasis: textPainter.textWidthBasis,
      heightBehavior: textPainter.textHeightBehavior,
    );
    _haloCache[textPainter] = entry;
  }

  entry.painter.paint(canvas, offset);
  textPainter.paint(canvas, offset);
}

InlineSpan _copySpanWithForeground(InlineSpan span, Paint foreground) {
  if (span is! TextSpan) return span;

  final style =
      span.style?.copyWith(foreground: foreground) ??
      TextStyle(foreground: foreground);

  final children = span.children;
  if (children == null || children.isEmpty) {
    return TextSpan(
      text: span.text,
      style: style,
      recognizer: span.recognizer,
      mouseCursor: span.mouseCursor,
      onEnter: span.onEnter,
      onExit: span.onExit,
      semanticsLabel: span.semanticsLabel,
      locale: span.locale,
      spellOut: span.spellOut,
    );
  }

  return TextSpan(
    text: span.text,
    children: children
        .map((child) => _copySpanWithForeground(child, foreground))
        .toList(growable: false),
    style: style,
    recognizer: span.recognizer,
    mouseCursor: span.mouseCursor,
    onEnter: span.onEnter,
    onExit: span.onExit,
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}
