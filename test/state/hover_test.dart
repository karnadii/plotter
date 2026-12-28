// Coverage for InteractionHandler's snap/probe pointer-routing branches.
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/state/viewport_manager.dart';

PointerHoverEvent _hover(Offset at) =>
    PointerHoverEvent(position: at, kind: PointerDeviceKind.mouse);

TapUpDetails _tap(Offset at) => TapUpDetails(
  kind: PointerDeviceKind.mouse,
  localPosition: at,
  globalPosition: at,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final interactive = ResolvedConfig(
    interaction: const PlotInteraction(
      enableCrosshair: true,
      enableSnapToCurve: true,
      poiVisibility: PoiVisibility.always,
    ),
    theme: PlotTheme.light(),
  );
  final passive = ResolvedConfig(
    interaction: const PlotInteraction(
      enableCrosshair: false,
      enableSnapToCurve: false,
      poiVisibility: PoiVisibility.none,
    ),
    theme: PlotTheme.light(),
  );
  const size = Size(400, 300);

  for (var i = 0; i < 40; i++) {
    test('hover clears state when all interactions disabled $i', () {
      final vm = ViewportManager(config: passive);
      final handler = InteractionHandler.local(vm);
      handler.onHover(_hover(Offset(i * 5.0, i * 4.0)), size, null);
      expect(handler.mousePositionSignal.value, isNull);
      expect(handler.isMouseOverSignal.value, isFalse);
      expect(handler.snapResultSignal.value, isNull);
    });
  }

  for (var i = 0; i < 40; i++) {
    test('hover with draggable points and parameters $i', () {
      final vm = ViewportManager(config: interactive);
      final handler = InteractionHandler.local(vm);
      final points = [
        DraggablePoint(xParam: 'a$i', yParam: 'b$i', dragMode: DragMode.free),
      ];
      final params = PlotParameters.from({
        'a$i': i.toDouble(),
        'b$i': (i % 7).toDouble(),
      });
      expect(
        () => handler.onHover(
          _hover(Offset(i * 6.0, i * 5.0)),
          size,
          null,
          draggablePoints: points,
          parameters: params,
        ),
        returnsNormally,
      );
      expect(handler.isMouseOverSignal.value, isTrue);
    });
  }

  for (var i = 0; i < 30; i++) {
    test('pointer down/up and exit keep state consistent $i', () {
      final vm = ViewportManager(config: interactive);
      final handler = InteractionHandler.local(vm);
      handler.onPointerDown(
        PointerDownEvent(position: Offset(i.toDouble(), i.toDouble())),
        size,
        null,
      );
      handler.onPointerUp(
        PointerUpEvent(position: Offset(i.toDouble(), i.toDouble())),
      );
      handler.onExit(_hover(Offset.zero));
      expect(handler.isMouseOverSignal.value, isFalse);
      expect(handler.snapResultSignal.value, isNull);
    });
  }

  for (var i = 0; i < 30; i++) {
    test('tap with no frame clears selection $i', () {
      final vm = ViewportManager(config: interactive);
      final handler = InteractionHandler.local(vm);
      handler.onTap(_tap(Offset(i.toDouble(), i.toDouble())), size, null);
      expect(handler.selectedSeriesSignal.value, isEmpty);
    });
  }
}
