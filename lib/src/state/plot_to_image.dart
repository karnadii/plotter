import '../rendering/pan_zoom.dart';

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../rendering/resolved_config.dart';
import '../series/plot_parameters.dart';
import '../sampling/plot_sampler.dart';
import '../series/plot_spec.dart';
import '../rendering/painters/chrome_plot_painter.dart';
import '../rendering/painters/legend_painter.dart';
import '../rendering/painters/paint_pass.dart';
import '../rendering/painters/plot_painter.dart';
import '../rendering/plot_render_context.dart';
import '../rendering/plot_renderers_lookup.dart';

/// Where the legend goes in a picture of a plot.
enum PlotImageLegend {
  /// There is none.
  none,

  /// On the plot, where `LegendStyle.position` puts it on the screen.
  inside,

  /// Below the plot, so that it covers nothing. The plot gets the rest of the
  /// picture.
  below,
}

/// Renders a plot to an image, without a widget.
abstract final class PlotToImage {
  /// Renders the plot to an off-screen [ui.Image], including the chrome
  /// layers (background, grid, axes, labels, title) underneath the sampled
  /// series — the same compositing order the on-screen [StaticPlot] uses
  /// (`ChromePlotPainter` below `StaticPlotPainter` sharing one render context).
  ///
  /// Note: the rendered image reflects the *unselected* state of the series
  /// list. The selection-highlight dimming and the `selectedSeries` overlay
  /// are interactive-only state on `PlotController` and do not propagate to
  /// `PlotToImage.toUiImage`. To capture a specific selection, pass a
  /// filtered `series` list (excluding the non-selected ones) and re-render.
  ///
  /// With a [legend], the picture shows the names of the series and the color
  /// scales too, also when the theme hides them on the screen. [textDirection]
  /// is the one of its reader.
  ///
  /// **Important:** The caller takes ownership of the returned [ui.Image] and
  /// is responsible for calling [ui.Image.dispose] when done to release native
  /// GPU resources. Failing to dispose will cause memory leaks.
  ///
  /// Physical image dimensions are the logical dimensions multiplied by the
  /// device pixel ratio, then truncated to whole pixels. All inputs must be
  /// finite and positive, and each physical pixel dimension must fit a
  /// positive signed 32-bit integer. Actual allocation limits depend on the
  /// rendering backend. For a simpler API that handles disposal automatically,
  /// use [toPng].
  static Future<ui.Image> toUiImage({
    required PlotSpec spec,
    required ResolvedConfig config,
    required PanZoom panZoom,
    required PlotSampler sampler,
    required Size size,
    PlotParameters parameters = PlotParameters.empty,
    double devicePixelRatio = 1.0,
    PlotImageLegend legend = PlotImageLegend.none,
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    if (!size.width.isFinite ||
        !size.height.isFinite ||
        size.width <= 0 ||
        size.height <= 0) {
      throw ArgumentError.value(
        size,
        'size',
        'Must have finite positive dimensions',
      );
    }
    if (!devicePixelRatio.isFinite || devicePixelRatio <= 0) {
      throw ArgumentError.value(
        devicePixelRatio,
        'devicePixelRatio',
        'Must be finite and positive',
      );
    }
    final scaledSize = Size(
      size.width * devicePixelRatio,
      size.height * devicePixelRatio,
    );
    // Flutter's native picture dimensions must fit signed 32-bit integers.
    // Validate before allocating a recorder or asking a sampler to do work.
    const exclusivePixelLimit = 0x80000000;
    if (!scaledSize.width.isFinite ||
        !scaledSize.height.isFinite ||
        scaledSize.width < 1 ||
        scaledSize.height < 1 ||
        scaledSize.width >= exclusivePixelLimit ||
        scaledSize.height >= exclusivePixelLimit) {
      throw ArgumentError.value(
        scaledSize,
        'physicalSize',
        'Each truncated pixel dimension must fit a positive 32-bit integer',
      );
    }
    final recorder = ui.PictureRecorder();
    var recorded = false;
    try {
      final canvas = Canvas(recorder);
      final names = _layOutLegend(spec, config, size, legend, textDirection);
      final below = legend == PlotImageLegend.below && !names.size.isEmpty
          ? names.size.height + 2 * _legendMargin
          : 0.0;
      final plotSize = Size(size.width, size.height - below);
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: spec,
          config: config,
          panZoom: panZoom,
          size: plotSize,
          parameters: parameters,
          revision: 0,
        ),
      );
      final effectiveConfig =
          config.viewport.isFitted && frame.fittedViewport != null
          ? config.copyWith(viewport: frame.fittedViewport)
          : config;
      final clamped = PanZoom.clamp(panZoom, effectiveConfig);

      // Share one render context between chrome and series layers, matching
      // the on-screen compositing in StaticPlot.
      final ctx = PlotRenderContext(effectiveConfig, clamped, plotSize);
      // `scaledSize` is the physical pixel size of the resulting image
      // (canvas-space units after `canvas.scale(devicePixelRatio)`). The
      // painters themselves still operate in logical size; the scale
      // transforms logical to physical pixels.

      canvas.scale(devicePixelRatio, devicePixelRatio);
      canvas.drawColor(config.theme.backgroundColor, BlendMode.src);
      canvas.save();
      // Clip in logical units (post-scale transform maps it to physical).
      canvas.clipRect(Offset.zero & plotSize);
      for (final pass
          in effectiveConfig.renderers.hasBackdrop(frame)
              ? const [PaintPass.ground, PaintPass.front]
              : const [PaintPass.all]) {
        ChromePlotPainter(
          config: effectiveConfig,
          panZoom: clamped,
          ctx: ctx,
          pass: pass,
        ).paint(canvas, plotSize);
        StaticPlotPainter(
          frame: frame,
          config: effectiveConfig,
          panZoom: clamped,
          ctx: ctx,
          pass: pass,
        ).paint(canvas, plotSize);
      }

      canvas.restore();
      switch (legend) {
        case PlotImageLegend.none:
          break;
        case PlotImageLegend.inside:
          names.paintPanel(canvas, names.panelOn(plotSize), frame);
        case PlotImageLegend.below:
          names.paint(
            canvas,
            Offset(
              (size.width - names.size.width) / 2,
              plotSize.height + _legendMargin,
            ),
            frame,
          );
      }
      names.dispose();

      final picture = recorder.endRecording();
      recorded = true;
      // `picture.toImage` returns the image without releasing the
      // native picture handle. Without the `finally`, repeated
      // PNG exports accumulate native picture objects. Dispose
      // immediately after the image is built.
      try {
        return await picture.toImage(
          scaledSize.width.toInt(),
          scaledSize.height.toInt(),
        );
      } finally {
        picture.dispose();
      }
    } catch (e) {
      // If sampling throws before endRecording, end the recorder so its
      // native handle does not leak. Guarded by `recorded` so a failure
      // after a successful end (e.g. picture.toImage) does not call
      // endRecording a second time (which throws StateError and would
      // mask the original error).
      if (!recorded) {
        try {
          recorder.endRecording().dispose();
        } catch (_) {
          // Ignore recorder teardown errors; the original error below
          // is what the caller must see.
        }
      }
      rethrow;
    }
  }

  static const _legendMargin = 12.0;

  static LegendPainter _layOutLegend(
    PlotSpec spec,
    ResolvedConfig config,
    Size size,
    PlotImageLegend place,
    TextDirection textDirection,
  ) {
    final panel = config.theme.legend.padding + const EdgeInsets.all(8);
    return LegendPainter(
      place == PlotImageLegend.none ? const [] : spec.series,
      config,
      isWide: place == PlotImageLegend.below,
      textDirection: textDirection,
      // The plot keeps at least half of the picture.
      room: place == PlotImageLegend.below
          ? Size(
              size.width - 2 * _legendMargin,
              size.height / 2 - 2 * _legendMargin,
            )
          : (config.padding + panel).deflateSize(size),
    );
  }

  /// Renders the plot to PNG bytes and disposes the
  /// intermediate [ui.Image] before returning.
  static Future<Uint8List?> toPng({
    required PlotSpec spec,
    required ResolvedConfig config,
    required PanZoom panZoom,
    required PlotSampler sampler,
    required Size size,
    PlotParameters parameters = PlotParameters.empty,
    double devicePixelRatio = 1.0,
    PlotImageLegend legend = PlotImageLegend.none,
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    final image = await toUiImage(
      spec: spec,
      config: config,
      panZoom: panZoom,
      sampler: sampler,
      parameters: parameters,
      size: size,
      devicePixelRatio: devicePixelRatio,
      legend: legend,
      textDirection: textDirection,
    );
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      return byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } finally {
      image.dispose();
    }
  }

  /// Wraps [toPng] in a [MemoryImage] so the caller can drop the
  /// returned [ImageProvider] straight into an [Image] widget without
  /// owning a [ui.Image]. Flutter's image cache handles decoding and
  /// disposal — no `image.dispose()` bookkeeping on the host side.
  ///
  /// The trade-off vs. [toUiImage]: the render happens eagerly when
  /// the future is awaited (PNG encoding runs up front), and the
  /// bytes are held by the provider until the image cache evicts it.
  /// For a one-shot "I just want to render this in an `Image`
  /// widget" use case, that's the simpler API. For repeated redraws
  /// or large canvases, prefer [toUiImage] + manual disposal.
  ///
  /// Returns `null` if PNG encoding fails (matches [toPng]'s null
  /// contract); callers should `expect` or guard accordingly.
  static Future<ImageProvider?> toImageProvider({
    required PlotSpec spec,
    required ResolvedConfig config,
    required PanZoom panZoom,
    required PlotSampler sampler,
    required Size size,
    PlotParameters parameters = PlotParameters.empty,
    double devicePixelRatio = 1.0,
    PlotImageLegend legend = PlotImageLegend.none,
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    final bytes = await toPng(
      spec: spec,
      config: config,
      panZoom: panZoom,
      sampler: sampler,
      parameters: parameters,
      size: size,
      devicePixelRatio: devicePixelRatio,
      legend: legend,
      textDirection: textDirection,
    );
    if (bytes == null) return null;
    return MemoryImage(bytes);
  }
}
