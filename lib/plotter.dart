/// Interactive graphs of formulas, equations, shapes and data.
///
/// Start with [Plot], or [StaticPlot] for a picture that doesn't react. A
/// [PlotSpec] holds what to draw, a [PlotSeries] for each thing, and a
/// [PlotController] moves the view and says what is selected.
library;

// Plots
export 'src/widgets/overlays/text_series_widget_layer.dart'
    show TextSeriesBuilder;
export 'src/widgets/parameter_animation.dart'
    show ParameterAnimation, AnimatedParameter;
export 'src/widgets/plot.dart';
export 'src/widgets/series_trace_animation.dart' show SeriesTraceAnimation;
export 'src/widgets/static_plot.dart';

// Moving, selecting and drawing
export 'src/rendering/pan_zoom.dart';
export 'src/state/linked_pan_zoom_group.dart';
export 'src/state/plot_controller.dart' show PlotController;
export 'src/state/plot_signals.dart' show PlotSignals;
export 'src/state/plot_to_image.dart';
export 'src/state/plot_tool.dart';

// Settings
export 'src/config/axis_style.dart';
export 'src/config/drag_mode.dart';
export 'src/config/draggable_point.dart';
export 'src/config/nice_step_resolver.dart';
export 'src/config/opacity_layers.dart';
export 'src/config/plot_chrome_config.dart';
export 'src/config/plot_grid.dart';
export 'src/config/plot_interaction.dart';
export 'src/config/scale_spec.dart';
export 'src/config/secondary_axis_spec.dart';
export 'src/config/viewport_spec.dart';
export 'src/core/date_ticks.dart' show DateTickUnit;
export 'src/l10n/plot_localizations.dart';
export 'src/l10n/plot_localizations_delegate.dart';

// Look
export 'src/style/control_dock_style.dart';
export 'src/style/coordinate_readout_style.dart';
export 'src/style/crosshair_style.dart';
export 'src/style/help_overlay_style.dart';
export 'src/style/legend_style.dart';
export 'src/style/pinch_zoom_overlay_style.dart';
export 'src/style/plot_overlay_position.dart';
export 'src/style/plot_theme.dart';
export 'src/style/selection_style.dart';

// Series, shapes and annotations
export 'src/annotation/plot_annotation.dart'
    show
        PlotAnnotation,
        PointAnnotation,
        VerticalLineAnnotation,
        HorizontalLineAnnotation,
        TextAnnotation,
        LatexAnnotation,
        LatexBuilder;
export 'src/series/plot_parameters.dart';
export 'src/series/plot_point.dart';
export 'src/series/plot_series.dart';
export 'src/series/plot_spec.dart' show PlotSpec;
export 'src/series/poi_kind.dart';
export 'src/series/series_style.dart';

// Overlays
export 'src/widgets/overlays/dock_item.dart'
    show PlotDockItem, PlotDockButton, PlotDockDivider;
export 'src/widgets/overlays/expression_legend.dart' show LegendLabelBuilder;
export 'src/widgets/overlays/plot_overlay.dart'
    show PlotOverlay, PlotOverlayContext;
export 'src/widgets/overlays/poi_detail_card.dart'
    show PoiDetailCard, PoiDetailCardOverlay;
export 'src/widgets/overlays/positioned_overlay.dart' show PositionedOverlay;
export 'src/widgets/overlays/probe_overlay.dart';

// Formulas
export 'src/parsing/expression_parser.dart';
export 'src/parsing/implicit_resolution.dart' show ImplicitResolution;
export 'src/parsing/math_parser.dart';

// Sampling
export 'src/frame/plot_frame.dart';
export 'src/frame/plot_projection.dart';
export 'src/frame/poi_hit.dart';
export 'src/frame/sampled_curve.dart';
export 'src/sampling/batch/batch_curve_sampler.dart';
export 'src/sampling/plot_sampler.dart';
export 'src/sampling/sync_expression_sampler.dart';

// Renderers of your own
export 'src/rendering/annotations/annotation_guards.dart';
export 'src/rendering/annotations/annotation_painter.dart';
export 'src/rendering/built_in_chrome_renderers.dart'
    hide builtInChromeRenderers;
export 'src/rendering/chrome_renderer.dart';
export 'src/rendering/interfaces/plot_renderers.dart';
export 'src/rendering/interfaces/series_renderer.dart';
export 'src/rendering/interfaces/series_renderer_registry.dart';
export 'src/rendering/interfaces/series_sample_context.dart';
export 'src/rendering/plot_render_context.dart';
export 'src/rendering/resolved_config.dart';

// Enums, numbers and geometry
export 'src/core/axis_span.dart' show AxisSpan;
export 'src/core/enums.dart';
export 'src/core/math/riemann_kernel.dart' show RiemannMethod, RiemannRectangle;
export 'src/core/plot_conic.dart';
export 'src/core/plot_geometry.dart';
export 'src/core/plot_transform.dart';
export 'src/core/plot_math.dart';
export 'src/core/plot_number_formatter.dart';
export 'src/core/viewport_range.dart' show ViewportRange;
