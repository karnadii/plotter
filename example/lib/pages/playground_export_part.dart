part of 'playground_page.dart';

extension _PlaygroundExportExt on _PlaygroundPageState {
  Future<void> _exportPng() async {
    try {
      final bytes = await _controller.toPng(
        devicePixelRatio: 2,
        legend: PlotImageLegend.below,
      );
      if (bytes == null || !mounted) return;
      final name =
          'playground_plot_${DateTime.now().millisecondsSinceEpoch}.png';
      final ok = await downloadImage(bytes, name);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ok ? 'Saved as $name' : 'Download failed')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Export error: $e')));
    }
  }
}
