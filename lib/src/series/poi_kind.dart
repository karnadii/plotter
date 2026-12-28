/// The semantic role of a point of interest on a sampled curve.
///
/// Sampler-derived [SampledPoint]s can carry a [PoiKind] so the
/// renderer can label them ("Root", "Maximum", "y-intercept"),
/// the interaction handler can prioritize them in tap-to-detail
/// hit testing, and a localized detail card can show the kind
/// in the user's language via [PlotLocalizations.poiKindLabel].
///
/// New kinds must be appended to preserve the wire format. The
/// `.name` string is the stable serialization form.
enum PoiKind {
  /// Curve crosses the x-axis (y == 0).
  root,

  /// Curve crosses the y-axis (x == 0).
  yIntercept,

  /// Local minimum — slope sign change from negative to positive.
  minimum,

  /// Local maximum — slope sign change from positive to negative.
  maximum,

  /// Intersection between two sampled curves. Produced by the
  /// Step 3.3 sampler; the kind is reserved here so the
  /// renderer/label path doesn't need a follow-up type change.
  intersection,

  /// Inflection point — the curve's concavity changes sign.
  inflection,

  /// Vertical asymptote — a pole where the curve diverges to ±infinity.
  asymptote,
}
