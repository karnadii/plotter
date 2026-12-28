part of 'plot_series.dart';

/// A text annotation placed at [position].
///
/// The coordinates of [position] can be fixed numbers or mathematical
/// expressions evaluated against active plot parameters.

final class TextSeries extends PlotSeries {
  /// The literal text rendered at the annotation point.
  final String text;

  /// World-space anchor coordinates.
  final PlotPoint position;

  /// Optional predicate expression evaluated with `x` bound to the anchor x coordinate.
  final String? domainPredicate;

  /// Font size in logical pixels used by the canvas text painter.
  final double fontSize;

  /// Anchor point of the rendered text relative to its world position.
  /// `justify` anchors left, like the canvas path. Note: this selects
  /// the anchor edge only — it is forwarded to `TextPainter` where it
  /// affects multiline layout, but single-line positioning is fully
  /// determined by the anchor math, not by the painter.
  final TextAlign textAlign;

  /// Additional pixel offset applied after the text-anchored (x, y) point.
  final Offset offset;

  /// Rotation in radians, clockwise (matches Flutter's
  /// `Transform.rotate` and `ImageSeries.rotation`). Default `0.0`
  /// — no rotation. Pivot is the same point `textAlign` already
  /// anchors the text at; see the docs for the shared rotation
  /// contract across `TextAnnotation`, `TextSeries`, and
  /// `LatexAnnotation`.
  final double rotation;

  /// When `true`, the series is rendered as a Flutter widget overlay
  /// at the world position derived from [position] instead of being
  /// painted into the canvas via `TextPainter`. The host supplies the widget
  /// through `Plot.textSeriesBuilder` / `StaticPlot.textSeriesBuilder` — the
  /// data model carries only this pure-data opt-in marker, never a
  /// `Widget` or builder closure. Use it for LaTeX (via
  /// `flutter_math_fork`), mixed inline math, or any other widget-based
  /// label. When `false` (default), the canvas path runs — plain
  /// text only.
  ///
  /// Builder contract: the host builder receives the raw [TextSeries],
  /// so it must call [resolvedText] (not [text]) to honor
  /// [substitutions], and copy [fontSize] and the style color/opacity
  /// itself — the layer only positions the output. The output is
  /// shifted by fractional translation per [textAlign] (same anchor
  /// as the canvas path) and laid out at intrinsic size. Pointer
  /// events pass through to the canvas (the widget is wrapped in
  /// `IgnorePointer`).
  ///
  /// The widget rebuilds on every viewport change AND every
  /// parameter change so the position stays in sync with the
  /// data layer (drag a `DraggablePoint` and the widget follows).
  final bool widgetOverlay;

  /// Optional `${key}` substitution map. When non-null, every
  /// `${key}` in [text] is replaced by `substitutions[key]` before
  /// the text is rendered (canvas path or widget path). Unknown
  /// keys are left intact so the host can see what was missed —
  /// fail-soft contract. See [TextSeries.substituteValues] for the exact
  /// marker grammar. Hosts wiring expression-style substitution
  /// (`${a + b}`) should resolve those in their own builder.
  final Map<String, double>? substitutions;

  /// Creates a [TextSeries] annotation anchored at [position].
  ///
  /// Programmer errors (non-positive/non-finite [fontSize], non-finite
  /// [offset]/[rotation]) are debug asserts mirrored by runtime
  /// [ArgumentError] throws (asserts are stripped in release); both
  /// render paths skip invalid series in release.
  TextSeries({
    required this.text,
    required this.position,
    this.fontSize = 14.0,
    this.textAlign = TextAlign.center,
    this.offset = Offset.zero,
    this.rotation = 0.0,
    this.widgetOverlay = false,
    this.substitutions,
    this.domainPredicate,
    super.label,
    super.style,
    super.color,
    super.yAxis,
    super.showInLegend = false,
    super.id,
    super.visible,
  }) : assert(
         fontSize.isFinite && fontSize > 0,
         'TextSeries: fontSize must be finite and positive.',
       ),
       assert(
         offset.dx.isFinite && offset.dy.isFinite,
         'TextSeries: offset must be finite.',
       ),
       assert(rotation.isFinite, 'TextSeries: rotation must be finite.') {
    _requireFinitePoint(position, 'position');
    if (!(fontSize.isFinite && fontSize > 0)) {
      throw ArgumentError.value(
        fontSize,
        'fontSize',
        'TextSeries: fontSize must be finite and positive.',
      );
    }
    if (!(offset.dx.isFinite && offset.dy.isFinite)) {
      throw ArgumentError.value(
        offset,
        'offset',
        'TextSeries: offset must be finite.',
      );
    }
    if (!rotation.isFinite) {
      throw ArgumentError.value(
        rotation,
        'rotation',
        'TextSeries: rotation must be finite.',
      );
    }
  }

  /// The [text] with the values of [substitutions] in it.
  ///
  /// Pass `PlotLocalizations.localizeNumber` for [localizeNumber], so that the
  /// values are written the way the reader's language does.
  String resolvedText({String Function(String number)? localizeNumber}) =>
      substitutions == null
      ? text
      : TextSeries.substituteValues(
          text,
          substitutions!,
          localizeNumber: localizeNumber,
        );

  /// Substitutes every `${key}` marker in [text] with the matching entry from
  /// [values], returning a new string with all substitutions applied.
  ///
  /// Unknown keys are left intact (`${key}`). A whole number has no decimals, and
  /// a sum like `0.1 + 0.2` shows `0.3` instead of all that a `double` holds.
  /// [localizeNumber] can rewrite the numbers for a language.
  static String substituteValues(
    String text,
    Map<String, double> values, {
    String Function(String number)? localizeNumber,
  }) {
    if (text.isEmpty || values.isEmpty) return text;
    return text.replaceAllMapped(_substitutionMarker, (m) {
      final key = m.group(1)!;
      final v = values[key];
      if (v == null) return m.group(0)!;
      final number = _numberText(v);
      return localizeNumber == null ? number : localizeNumber(number);
    });
  }

  static String _numberText(double value) {
    if (!value.isFinite || value.abs() >= 1e15) {
      return PlotNumberFormatter.format(value);
    }
    if (value == value.truncateToDouble()) return value.toInt().toString();
    // The last digits of a double are only the noise of the calculation.
    return double.parse(value.toStringAsPrecision(12)).toString();
  }

  static final RegExp _substitutionMarker = RegExp(
    r'\$\{\s*([A-Za-z_\$][A-Za-z0-9_\$]*)\s*\}',
  );

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates font size, offset, and
  /// rotation.
  ///
  /// [widgetOverlay] is a pure-data flag: flipping it switches the
  /// render path but does not change the sampled frame. This series
  /// has no `lineWidth`/`dashPattern` shortcuts — pass a replacement
  /// [style] to restyle.
  TextSeries copyWith({
    String? text,
    PlotPoint? position,
    double? fontSize,
    TextAlign? textAlign,
    Offset? offset,
    double? rotation,
    bool? widgetOverlay,
    Map<String, double>? substitutions,
    bool clearSubstitutions = false,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    YAxisSide? yAxis,
    bool? showInLegend,
    String? domainPredicate,
    bool clearDomainPredicate = false,
    Object? id,
    bool clearId = false,
    bool? visible,
  }) => TextSeries(
    text: text ?? this.text,
    position: position ?? this.position,
    fontSize: fontSize ?? this.fontSize,
    textAlign: textAlign ?? this.textAlign,
    offset: offset ?? this.offset,
    rotation: rotation ?? this.rotation,
    widgetOverlay: widgetOverlay ?? this.widgetOverlay,
    substitutions: clearSubstitutions
        ? null
        : (substitutions ?? this.substitutions),
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
    domainPredicate: clearDomainPredicate
        ? null
        : (domainPredicate ?? this.domainPredicate),
    id: clearId ? null : (id ?? this.id),
    visible: visible ?? this.visible,
  );

  @override
  TextSeries transformedBy(PlotTransform transform, {Object? id}) =>
      copyWith(position: position.transformedBy(transform), id: id);

  /// [Equatable] value equality fields for this series.
  ///
  /// [widgetOverlay] participates in equality because it is a plain
  /// `bool` marker — no closure identity is involved.
  @override
  List<Object?> get props => [
    text,
    position,
    fontSize,
    textAlign,
    offset,
    rotation,
    widgetOverlay,
    substitutions,
    domainPredicate,
    ...baseProps,
  ];

  /// Returns the post-substitution text as the legend label for this series.
  @override
  String defaultLabel(int index) => resolvedText();
}
