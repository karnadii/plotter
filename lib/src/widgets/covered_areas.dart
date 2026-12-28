import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Where the legend and the buttons are on the canvas, so that the axis titles
/// keep out of their way.
class CoveredAreas extends ChangeNotifier
    implements ValueListenable<List<Rect>> {
  final Map<Object, Rect> _areas = {};

  @override
  List<Rect> value = const [];

  /// The areas of the plot around [context], or null outside one.
  static CoveredAreas? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CoveredAreasScope>()?.areas;

  void _set(Object owner, Rect? area) {
    if (area == null ? _areas.remove(owner) == null : _areas[owner] == area) {
      return;
    }
    if (area != null) _areas[owner] = area;
    value = List.unmodifiable(_areas.values);
    notifyListeners();
  }
}

/// Gives the plot in [child] its [CoveredAreas].
class CoveredAreasProvider extends StatefulWidget {
  /// Creates the provider. The [child] fills the canvas.
  const CoveredAreasProvider({super.key, required this.child});

  /// The canvas and what is on it.
  final Widget child;

  @override
  State<CoveredAreasProvider> createState() => _CoveredAreasProviderState();
}

class _CoveredAreasProviderState extends State<CoveredAreasProvider> {
  final _areas = CoveredAreas();

  @override
  void dispose() {
    _areas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _CoveredAreasScope(areas: _areas, canvas: context, child: widget.child);
}

class _CoveredAreasScope extends InheritedWidget {
  const _CoveredAreasScope({
    required this.areas,
    required this.canvas,
    required super.child,
  });

  final CoveredAreas areas;
  final BuildContext canvas;

  @override
  bool updateShouldNotify(_CoveredAreasScope old) => areas != old.areas;
}

/// Tells the [CoveredAreas] of the plot where its child is.
class CoversCanvas extends SingleChildRenderObjectWidget {
  /// Creates a widget that does nothing else to its child.
  const CoversCanvas({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCover(
    context.dependOnInheritedWidgetOfExactType<_CoveredAreasScope>(),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderCover).scope = context
          .dependOnInheritedWidgetOfExactType<_CoveredAreasScope>();
}

class _RenderCover extends RenderProxyBox {
  _RenderCover(this.scope);

  _CoveredAreasScope? scope;
  bool _isScheduled = false;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (_isScheduled || scope == null) return;
    _isScheduled = true;
    // Where it is on the canvas is known once the whole plot is laid out.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _isScheduled = false;
      final canvas = scope?.canvas;
      if (!attached || !hasSize || canvas == null || !canvas.mounted) return;
      final origin = localToGlobal(
        Offset.zero,
        ancestor: canvas.findRenderObject(),
      );
      scope?.areas._set(this, size.isEmpty ? null : origin & size);
    });
  }

  @override
  void detach() {
    final scope = this.scope;
    super.detach();
    if (scope == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!attached && scope.canvas.mounted) scope.areas._set(this, null);
    });
  }
}
