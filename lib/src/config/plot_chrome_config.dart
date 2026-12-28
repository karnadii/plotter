import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import 'nice_step_resolver.dart';
import 'opacity_layers.dart';

/// How far apart grid lines and axis numbers are, and how strongly they show.
///
/// `Plot`, `StaticPlot`, and `ResolvedConfig` default to
/// [PlotChromeConfig.standard].
@immutable
final class PlotChromeConfig extends Equatable {
  /// Creates a chrome engine configuration.
  const PlotChromeConfig({
    this.opacity = OpacityLayers.standard,
    this.stepResolver = LadderNiceStepResolver.decimal,
    this.targetPixelGap = 80,
    this.smallCanvasGap = 56,
    this.smallCanvasThreshold = 400,
  });

  /// Composited opacity layers.
  final OpacityLayers opacity;

  /// Step-resolution strategy.
  final NiceStepResolver stepResolver;

  /// Target pixels per major grid line/label.
  final double targetPixelGap;

  /// Target pixels per major grid line on a small canvas, such as a phone.
  /// Smaller than [targetPixelGap], so a narrow plot still shows enough
  /// numbers to read a value from.
  final double smallCanvasGap;

  /// Short-side threshold (pixels) below which [smallCanvasGap] is used.
  final double smallCanvasThreshold;

  /// Default chrome engine configuration.
  static const standard = PlotChromeConfig();

  /// Returns a copy with selected fields replaced.
  PlotChromeConfig copyWith({
    OpacityLayers? opacity,
    NiceStepResolver? stepResolver,
    double? targetPixelGap,
    double? smallCanvasGap,
    double? smallCanvasThreshold,
  }) => PlotChromeConfig(
    opacity: opacity ?? this.opacity,
    stepResolver: stepResolver ?? this.stepResolver,
    targetPixelGap: targetPixelGap ?? this.targetPixelGap,
    smallCanvasGap: smallCanvasGap ?? this.smallCanvasGap,
    smallCanvasThreshold: smallCanvasThreshold ?? this.smallCanvasThreshold,
  );

  @override
  List<Object?> get props => [
    opacity,
    stepResolver,
    targetPixelGap,
    smallCanvasGap,
    smallCanvasThreshold,
  ];
}
