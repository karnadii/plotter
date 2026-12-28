# Roadmap

What is planned. What is done is in the [changelog](CHANGELOG.md).

plotter helps Flutter apps to build graphing calculators and interactive figures: it
samples, draws and answers what is under a finger. The app around it has the input
fields, the sliders and the saved files.

## Before 1.0.0

- Test gestures and frame times on physical Android and iOS devices.
- Check navigation and spoken feedback with TalkBack and VoiceOver.

## After 1.0.0

- Support drawing from the keyboard. Move a point with the arrow keys and press
  Enter to place it with `Plot.tool`.

## Later, when someone needs it

These would be packages of their own, so that plotter stays small. Please open an
issue if you need one.

- Ready-made drawing tools and a toolbar, on top of `Plot.tool`.
- Export to SVG and PDF.
- Animations as a video or a GIF.
- 3D surfaces.
- Geometry with constraints and loci.

## Not planned

- Symbolic algebra. `ExpressionParser` is the place to put in an engine that has it.
- Maps, sound, and live connections to a data source.
- Saving plots to a file. An app knows best what its users change, so the format is
  the app's.
