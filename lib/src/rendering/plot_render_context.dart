import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:material_ui/material_ui.dart';

import '../core/date_ticks.dart';
import '../core/guards.dart';
import '../core/plot_number_formatter.dart';
import 'resolved_config.dart';
import '../core/viewport_range.dart';
import '../core/grid_spacing_calculator.dart';
import '../core/enums.dart';
import '../core/text_direction.dart';
import '../core/transforms.dart';
import 'pan_zoom.dart';
import '../frame/plot_projection.dart';
import '../config/plot_grid.dart';
import 'axes/axis_step.dart';
part 'plot_render_context_linear_part.dart';
part 'plot_render_context_log_part.dart';
part 'plot_render_context_core_part.dart';
part 'plot_render_context_math_part.dart';
part 'plot_render_context_projection_part.dart';
part 'plot_render_context_text_part.dart';
