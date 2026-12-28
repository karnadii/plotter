import 'package:material_ui/material_ui.dart';

import '../l10n/plot_localizations.dart';

/// Visible only while an asynchronous plot sampler has no frame to paint.
///
/// Keeping this state explicit avoids presenting the grid-only first frame as
/// a broken or re-evaluating plot. Once a frame exists, callers retain it
/// during later samples instead of showing this indicator again.
class PlotSamplingIndicator extends StatelessWidget {
  /// Creates a first-frame sampling indicator.
  const PlotSamplingIndicator({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Center(
      child: Semantics(
        label: PlotLocalizations.of(context).samplingIndicatorLabel,
        child: const SizedBox(
          key: ValueKey('plot-sampling-indicator'),
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    ),
  );
}
