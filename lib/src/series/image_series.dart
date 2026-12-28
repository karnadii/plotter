part of 'plot_series.dart';

/// An image rendered onto the plot coordinate space.
///
/// Use [center] to specify the math-space center coordinate of the image,
/// and [width] and [height] to define its math-space dimensions.
///
/// [image] is included in [props] deliberately: [ui.Image] uses
/// identity equality, so two freshly-decoded copies of the same source
/// are not `==`. That mismatch is what we want — it makes `Plot`'s
/// `didUpdateWidget` notice when the image finishes loading and
/// triggers a re-sample. If you need dedup, key on the (center, width,
/// height) tuple and look up the image separately.
///
/// When [interactive] is `true`, the plot draws a draggable body
/// over the image. Drags are reported through
/// `Plot.onImagePositionChanged` — the widget layer owns the callback
/// so this model stays pure data (no UI closures). Hosts typically
/// rebuild the [ImageSeries] (with `copyWith(center: ...)`) in response; the
/// overlay itself never mutates the series. Default `false` so
/// existing usages don't unexpectedly consume gestures.

final class ImageSeries extends PlotSeries {
  /// Decoded image to draw; `null` reserves the layout slot until the
  /// image finishes loading.
  final ui.Image? image;

  /// Math-space center coordinate of the image.
  final PlotPoint center;

  /// Math-space width of the image in coordinate units.
  final double width;

  /// Math-space height of the image in coordinate units.
  final double height;

  /// Paint opacity in the range `0.0`–`1.0`; default `1.0` (opaque).
  /// Multiplies with `style.opacity` when both are set.
  final double opacity;

  /// Rotation of the image around its center, in radians.
  final double rotation;

  /// When `true`, the image is rendered with a draggable body overlay
  /// that reports moves through `Plot.onImagePositionChanged`; default `false`.
  final bool interactive;

  /// Creates an image series anchored at [center] with
  /// the given [width] and [height] in coordinate units.
  ///
  /// Programmer errors (non-positive size, out-of-range opacity,
  /// non-finite rotation) are debug asserts mirrored by runtime
  /// [ArgumentError] throws (asserts are stripped in release); the
  /// renderer skips invalid series in release.
  ImageSeries({
    this.image,
    required this.center,
    required this.width,
    required this.height,
    this.opacity = 1.0,
    this.rotation = 0.0,
    this.interactive = false,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) : assert(width > 0, 'ImageSeries: width must be positive.'),
       assert(height > 0, 'ImageSeries: height must be positive.'),
       assert(
         opacity >= 0 && opacity <= 1,
         'ImageSeries: opacity must be in [0, 1].',
       ),
       assert(rotation.isFinite, 'ImageSeries: rotation must be finite.') {
    _requireFinitePoint(center, 'center');
    if (!(width > 0)) {
      throw ArgumentError.value(
        width,
        'width',
        'ImageSeries: width must be positive.',
      );
    }
    if (!(height > 0)) {
      throw ArgumentError.value(
        height,
        'height',
        'ImageSeries: height must be positive.',
      );
    }
    if (!(opacity >= 0 && opacity <= 1)) {
      throw ArgumentError.value(
        opacity,
        'opacity',
        'ImageSeries: opacity must be in [0, 1].',
      );
    }
    if (!rotation.isFinite) {
      throw ArgumentError.value(
        rotation,
        'rotation',
        'ImageSeries: rotation must be finite.',
      );
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates size, opacity, and rotation.
  ImageSeries copyWith({
    ui.Image? image,
    bool clearImage = false,
    PlotPoint? center,
    double? width,
    double? height,
    double? opacity,
    double? rotation,
    bool? interactive,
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
  }) => ImageSeries(
    image: clearImage ? null : (image ?? this.image),
    center: center ?? this.center,
    width: width ?? this.width,
    height: height ?? this.height,
    opacity: opacity ?? this.opacity,
    rotation: rotation ?? this.rotation,
    interactive: interactive ?? this.interactive,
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

  @override
  ImageSeries transformedBy(PlotTransform transform, {Object? id}) {
    // This angle goes clockwise, the one of the transform the other way.
    final turned = transform.mirrors ? -rotation : rotation;
    return copyWith(
      center: center.transformedBy(transform),
      width: width * transform.scale,
      height: height * transform.scale,
      rotation: turned - transform.angle,
      id: id,
    );
  }

  @override
  /// Equatable fields used to detect structural changes between series
  /// instances; includes [image] deliberately so freshly-decoded copies
  /// are treated as new content.
  List<Object?> get props => [
    image,
    center,
    width,
    height,
    opacity,
    rotation,
    interactive,
    ...baseProps,
  ];
}
