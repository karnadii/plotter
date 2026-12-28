import 'package:material_ui/material_ui.dart';

import '../../core/text_direction.dart';
import '../drawing/halo_text.dart';
import '../resolved_config.dart';

/// Paints the plot title in the room above the data that
/// [ResolvedConfig.padding] keeps for it.
class TitleRenderer {
  /// Draws the title on one line in the middle, cut with an ellipsis where it
  /// is too long.
  static void drawTitle(Canvas canvas, Size size, ResolvedConfig config) {
    final title = config.title;
    if (title == null || title.isEmpty) return;
    final padding = config.padding;
    final painter = TextPainter(
      text: TextSpan(text: title, style: config.titleTextStyle),
      textDirection: textDirectionOf(title),
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: '\u2026',
    )..layout(maxWidth: (size.width - 20).clamp(0, double.infinity));

    final center = padding.left + (size.width - padding.horizontal) / 2;
    final room = size.width - painter.width;
    paintTextWithHalo(
      canvas,
      painter,
      Offset(
        (center - painter.width / 2).clamp(0, room > 0 ? room : 0),
        (padding.top - painter.height) / 2,
      ),
      config.theme.backgroundColor,
    );
    painter.dispose();
  }
}
