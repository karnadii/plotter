import 'package:material_ui/material_ui.dart';

import '../style/plot_theme.dart';
import 'covered_areas.dart';

/// Builds a plot for the size it gets, and picks one where it gets none.
///
/// A list or a column leaves the height open. A plot is three quarters as high
/// as it is wide there, and 400 by 300 when both are open.
class PlotBox extends StatelessWidget {
  /// Creates the box around what [builder] makes.
  const PlotBox({super.key, required this.builder});

  /// Builds the plot for its size.
  final Widget Function(BuildContext context, Size size) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.hasBoundedWidth ? constraints.maxWidth : null;
      final height = constraints.hasBoundedHeight
          ? constraints.maxHeight
          : null;
      final size = Size(
        width ?? (height ?? 300) * 4 / 3,
        height ?? (width ?? 400) * 3 / 4,
      );
      return SizedBox.fromSize(size: size, child: builder(context, size));
    },
  );
}

/// The text size that the reader chose on their device, for the text on the
/// canvas.
///
/// Twice the usual size is the limit, since larger tick labels leave no room
/// for the plot.
TextScaler canvasTextScalerOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2);

/// What every overlay stands on: the font of the plot, and ink for the buttons
/// of the host, also where the app has no `Scaffold` around the plot.
class PlotOverlayBase extends StatelessWidget {
  /// Creates the base for [child] with the font of [theme].
  const PlotOverlayBase({super.key, required this.theme, required this.child});

  /// The look of the plot.
  final PlotTheme theme;

  /// The canvas and the overlays.
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    textStyle: Theme.of(context).textTheme.bodyMedium?.merge(theme.textStyle),
    child: CoveredAreasProvider(child: child),
  );
}
