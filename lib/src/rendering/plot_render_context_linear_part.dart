part of 'plot_render_context.dart';

class _LinearProjection {
  final Rect dataRect;
  final double adjustedXMin;
  final double adjustedXMax;
  final double adjustedYMin;
  final double adjustedYMax;
  final double xGridSpacing;
  final double yGridSpacing;
  final double padLeft;
  final double padTop;
  final double canvasHeightMinusPadBottom;
  final double dataWidth;
  final double dataHeight;

  const _LinearProjection({
    required this.dataRect,
    required this.adjustedXMin,
    required this.adjustedXMax,
    required this.adjustedYMin,
    required this.adjustedYMax,
    required this.xGridSpacing,
    required this.yGridSpacing,
    required this.padLeft,
    required this.padTop,
    required this.canvasHeightMinusPadBottom,
    required this.dataWidth,
    required this.dataHeight,
  });
}
