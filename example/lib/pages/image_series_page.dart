import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import '../widgets/demo_scaffold.dart';

class ImageSeriesPage extends StatefulWidget {
  const ImageSeriesPage({super.key});
  @override
  State<ImageSeriesPage> createState() => _ImageSeriesPageState();
}

class _ImageSeriesPageState extends State<ImageSeriesPage> {
  final PlotController _controller = PlotController();
  ui.Image? _image;

  // Center of the image — start at origin, moves when the user
  // drags the body (ImageSeries.interactive + onPositionChanged).
  Offset _center = Offset.zero;

  @override
  void initState() {
    super.initState();
    _createImage();
  }

  Future<void> _createImage() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..color = Colors.orange;
    canvas.drawCircle(const Offset(50, 50), 40, paint);
    paint.color = Colors.blue;
    canvas.drawRect(const Rect.fromLTWH(20, 20, 20, 20), paint);
    final picture = recorder.endRecording();
    final img = await picture.toImage(100, 100);
    if (mounted) setState(() => _image = img);
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Image Series',
      formula: 'Images in math coordinates',
      description:
          'Render an image centered at (x, y). Toggle "interactive" to '
          'drag the image body across the plot — the overlay forwards '
          'the drag to Plot.onImagePositionChanged, the host rebuilds '
          'the series with the new center.',
      controls: const [],
      controller: _controller,
      plot: _image == null
          ? const Center(child: CircularProgressIndicator())
          : Plot(
              spec: PlotSpec(
                series: [
                  ImageSeries(
                    image: _image!,
                    center: PlotPoint.at(_center.dx, _center.dy),
                    width: 4,
                    height: 4,
                    interactive: true,
                  ),
                ],
              ),
              onImagePositionChanged: (series, newCenter) {
                setState(() => _center = newCenter);
              },
              viewport: const ViewportSpec(
                xMin: -5,
                xMax: 5,
                yMin: -5,
                yMax: 5,
              ),
              controller: _controller,
            ),
    );
  }
}
