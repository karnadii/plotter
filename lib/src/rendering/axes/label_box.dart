import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

/// Immutable label geometry passed between placement strategies and painting.
@immutable
class LabelBox extends Equatable {
  /// Creates a label box.
  const LabelBox({
    required this.text,
    required this.bounds,
    required this.anchor,
  });

  /// Rendered text.
  final String text;

  /// Measured bounds in canvas coordinates.
  final Rect bounds;

  /// Preferred anchor point in canvas coordinates.
  final Offset anchor;

  @override
  List<Object?> get props => [text, bounds, anchor];
}

/// Collects accepted label boxes so later labels can skip overlaps.
class TakenAreas {
  /// Accepted boxes.
  final List<Rect> rects = <Rect>[];

  /// Adds [candidate] if it does not overlap an accepted box. Returns whether
  /// it was accepted.
  bool addIfFree(Rect candidate) {
    for (final rect in rects) {
      if (rect.overlaps(candidate)) return false;
    }
    rects.add(candidate);
    return true;
  }
}
