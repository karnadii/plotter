part of 'plot_series.dart';

/// An implicit relation (e.g. `x^2 + y^2 = 9`) or inequality
/// (e.g. `y <= sin(x)`).
///
/// Two construction styles are supported:
///
/// 1. **Raw expression** — pass the full string in [expression].
///   The sampler detects the operator (`<=`, `>=`, `<`, `>`,
///   `=`) and rewrites the expression to a single function of
///   `(x, y)` for marching-squares sampling.
///
/// 2. **Host-classified split** — pass [lhsExpression],
///   [rhsExpression], and [operator]. Hosts whose parser
///   already classifies the expression use this path: the
///   sampler trusts the classification and never inspects the
///   string for operators. Use this form whenever the
///   downstream engine has its own parser.

final class ImplicitSeries extends PlotSeries {
  /// The raw expression — only used when [operator] is null
  /// (raw-string fallback path). Ignored when the host supplies
  /// the split form. Exactly one of [expression] or the split
  /// form ([lhsExpression] + [rhsExpression] + [operator])
  /// must be provided.
  final String? expression;

  /// Host-classified left-hand side. When non-null together with
  /// [rhsExpression] and [operator], the sampler uses the split
  /// form and skips operator inference.
  final String? lhsExpression;

  /// Host-classified right-hand side.
  final String? rhsExpression;

  /// Host-classified operator.
  final ImplicitOperator? operator;

  /// Optional grid resolution override (cells per axis) for sampling.
  /// Null (default) keeps the pixel-derived grid (`canvas/4`, capped
  /// at 300). Set it to resolve world-scale features the pixel grid
  /// misses when zoomed out.
  final int? resolution;

  /// Maximum [resolution] per axis. The sampler evaluates
  /// `gridResolution²` cells, so unbounded values freeze the UI
  /// isolate (`600²` doubles ≈ 2.9 MB per cached entry).
  static const int maxResolution = 600;

  /// Minimum [resolution] per axis. Matches the pixel path's floor;
  /// an override exists for denser grids, not coarser ones.
  static const int minResolution = 10;

  /// Creates an implicit relation series. Exactly one of [expression]
  /// or the split form ([lhsExpression] + [rhsExpression] + [operator])
  /// must be supplied; the split form is all-or-nothing.
  ImplicitSeries({
    this.expression,
    this.lhsExpression,
    this.rhsExpression,
    this.operator,
    int? resolution,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) : resolution = validateGridResolution(
         resolution,
         min: minResolution,
         max: maxResolution,
       ),
       assert(
         // Trimmed from 3 blocks to 2. Block 1 enforces the
         // XOR (exactly one form supplied). Block 2 enforces the
         // split-form fields are all-or-nothing — the previous
         // design had a 3rd block that was a tautological
         // consequence of block 1 and was removed. Block 1 alone
         // misses `expression + partial split`, hence the need
         // for block 2.
         (expression != null) !=
             (lhsExpression != null &&
                 rhsExpression != null &&
                 operator != null),
         'ImplicitSeries: provide exactly one of `expression` or '
         'the split form (`lhsExpression` + `rhsExpression` + `operator`).',
       ),
       assert(
         lhsExpression == null && rhsExpression == null && operator == null ||
             (lhsExpression != null &&
                 rhsExpression != null &&
                 operator != null),
         'ImplicitSeries: split form is all-or-nothing — '
         'supply all three of `lhsExpression`, `rhsExpression`, '
         'and `operator`, or none of them.',
       ) {
    // Runtime validation mirroring the asserts above: asserts are stripped
    // in release builds, and without these throws an ImplicitSeries with
    // neither (or both) forms constructs, then crashes in the sampler on
    // `series.expression!` (curve_sampler.dart). Every sibling series type
    // throws ArgumentError in release; implicit must too.
    final hasExpression = expression != null;
    final hasSplit =
        lhsExpression != null && rhsExpression != null && operator != null;
    if (hasExpression == hasSplit) {
      throw ArgumentError(
        'ImplicitSeries: provide exactly one of `expression` or '
        'the split form (`lhsExpression` + `rhsExpression` + `operator`).',
      );
    }
    final splitCount =
        (lhsExpression != null ? 1 : 0) +
        (rhsExpression != null ? 1 : 0) +
        (operator != null ? 1 : 0);
    if (splitCount != 0 && splitCount != 3) {
      throw ArgumentError(
        'ImplicitSeries: split form is all-or-nothing — '
        'supply all three of `lhsExpression`, `rhsExpression`, '
        'and `operator`, or none of them.',
      );
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates the expression/split-form
  /// invariant.
  ImplicitSeries copyWith({
    String? expression,
    bool clearExpression = false,
    String? lhsExpression,
    bool clearLhsExpression = false,
    String? rhsExpression,
    bool clearRhsExpression = false,
    ImplicitOperator? operator,
    bool clearOperator = false,
    int? resolution,
    bool clearResolution = false,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide? yAxis,
    bool? showInLegend,
    Object? id,
    bool clearId = false,
    bool? visible,
  }) => ImplicitSeries(
    expression: clearExpression ? null : (expression ?? this.expression),
    lhsExpression: clearLhsExpression
        ? null
        : (lhsExpression ?? this.lhsExpression),
    rhsExpression: clearRhsExpression
        ? null
        : (rhsExpression ?? this.rhsExpression),
    operator: clearOperator ? null : (operator ?? this.operator),
    resolution: clearResolution ? null : (resolution ?? this.resolution),
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    lineWidth: lineWidth,
    dashPattern: dashPattern,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
    id: clearId ? null : (id ?? this.id),
    visible: visible ?? this.visible,
  );

  /// Equatable fields used for value equality (excludes [PlotSeries] visuals).
  @override
  List<Object?> get props => [
    expression,
    lhsExpression,
    rhsExpression,
    operator,
    resolution,
    ...baseProps,
  ];

  /// The two sides, such as `x^2 + y^2 = 9`, or else [expression].
  @override
  String? defaultLabel(int index) =>
      lhsExpression != null && rhsExpression != null && operator != null
      ? '$lhsExpression ${operator!.symbol} $rhsExpression'
      : expression;
}
