import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../drawing/halo_text.dart';
import '../../core/constants.dart';
import '../../core/guards.dart';
import '../grid/grid_renderer.dart';
import '../resolved_config.dart';
import '../../core/enums.dart';
import '../../series/plot_series.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_parameters.dart';
import '../../frame/poi_hit.dart';
import '../../config/drag_mode.dart';
import '../../config/draggable_point.dart';
import '../pan_zoom.dart';
import '../../core/text_direction.dart';
import '../../style/neutral_palette.dart';

import '../annotations/annotation_renderer.dart';
import '../../core/label_layout_cache.dart';
import 'paint_cache.dart';
import 'paint_pass.dart';
import 'crosshair_renderer.dart';
import '../plot_render_context.dart';
import '../interfaces/series_renderer.dart';
import '../interfaces/series_renderer_registry.dart';
import '../plot_renderers_lookup.dart';
import 'poi_visibility.dart' as poi_vis;

import '../../frame/curve_intersection_kernel.dart';
import '../../frame/sampled_curve.dart';
part 'plot_painter_utils_part.dart';
part 'static_plot_painter_part.dart';
part 'plot_effects_painter_part.dart';
part 'interactive_overlay_painter_part.dart';
part 'interactive_overlay_painter_helpers_part.dart';
