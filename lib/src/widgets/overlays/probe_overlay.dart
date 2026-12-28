import 'package:material_ui/material_ui.dart';

import '../../core/enums.dart';
import '../../core/text_direction.dart';
import '../../l10n/plot_localizations.dart';
import 'overlay_chrome.dart';
import 'plot_overlay.dart';

/// Shows the values under the pointer next to it.
///
/// Add it to `Plot.overlays`. It hides where the pointer leaves the data. The
/// text comes from [PlotLocalizations] unless [labelBuilder] makes its own.
final class ProbeOverlay extends PlotOverlay {
  /// Creates the probe.
  const ProbeOverlay({this.labelBuilder});

  /// Makes the text for the values `(x, y)` under the pointer, for example to
  /// show `f(x)`.
  final String Function(BuildContext context, double x, double y)? labelBuilder;

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) {
    final ctx = plot.view;
    return ValueListenableBuilder<Offset?>(
      valueListenable: plot.pointer,
      builder: (context, pointer, _) {
        if (pointer == null ||
            !pointer.dx.isFinite ||
            !pointer.dy.isFinite ||
            !ctx.dataRect.contains(pointer)) {
          return const SizedBox.shrink();
        }
        final x = ctx.unmapX(pointer.dx);
        final y = ctx.unmapYForAxis(pointer.dy, YAxisSide.left);
        if (!x.isFinite || !y.isFinite) return const SizedBox.shrink();

        final label =
            labelBuilder?.call(context, x, y) ?? ctx.formatPoint(x, y);
        final style = ctx.config.theme;
        final bg = style.legend.backgroundColor;
        return IgnorePointer(
          child: CustomSingleChildLayout(
            delegate: _ProbeLayout(pointer),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: bg,
                border: Border.all(color: style.legend.borderColor),
                borderRadius: BorderRadius.circular(6),
                boxShadow: shadcnOverlayShadows(bg),
              ),
              child: Text(
                label,
                textDirection: textDirectionOf(label),
                style: TextStyle(
                  color: style.legendTextColor,
                  fontSize: 11,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// Give the pill loose constraints while the overlay itself fills the chart.
class _ProbeLayout extends SingleChildLayoutDelegate {
  const _ProbeLayout(this.pointer);

  final Offset pointer;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    (pointer.dx + 12).clamp(0.0, size.width - childSize.width),
    (pointer.dy + 12).clamp(0.0, size.height - childSize.height),
  );

  @override
  bool shouldRelayout(_ProbeLayout oldDelegate) =>
      pointer != oldDelegate.pointer;
}
