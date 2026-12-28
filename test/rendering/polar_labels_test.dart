import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/grid/polar_label_placer.dart';

/// Labels of 20 by 10 pixels on rings around [center].
PolarLabelLayout place({
  double? step,
  bool sticky = false,
  Offset center = const Offset(200, 200),
  Rect rect = const Rect.fromLTWH(0, 0, 400, 400),
  double pixelsPerUnit = 20,
  double smallest = 0,
  double largest = 10,
  double ringStep = 2,
  AngleUnit unit = AngleUnit.degrees,
}) => PolarLabelPlacer(step: step, sticky: sticky).place(
  center: center,
  pixelsPerUnit: pixelsPerUnit,
  smallestRadius: smallest,
  largestRadius: largest,
  radialStep: ringStep,
  rayCount: 12,
  dataRect: rect,
  fontSize: 12,
  angleUnit: unit,
  measure: (text, style) => const Size(20, 10),
);

void main() {
  Set<String> texts(PolarLabelLayout layout) => {
    for (final label in layout.labels) label.text,
  };

  /// How far [anchor] is from the ray of [degrees] out of [center].
  double offRay(Offset anchor, Offset center, double degrees) {
    final ray = Offset.fromDirection(-degrees * math.pi / 180);
    final d = anchor - center;
    return (d.dx * ray.dy - d.dy * ray.dx).abs();
  }

  test('radians are reduced fractions of π', () {
    expect(PolarLabelPlacer.formatRadians(15, 12), 'π/12');
    expect(PolarLabelPlacer.formatRadians(30, 12), 'π/6');
    expect(PolarLabelPlacer.formatRadians(270, 12), '3π/2');
  });

  test('degrees, minutes and seconds have no fractions of π', () {
    final layout = place(unit: AngleUnit.degreesMinutesSeconds);
    expect(texts(layout), containsAll(['0°', '30°']));
    expect(texts(layout).where((text) => text.contains('π')), isEmpty);
  });

  group('the ring', () {
    test('is the outermost one that all labels fit on', () {
      final layout = place();
      expect(layout.chosenRing, 8);
      expect(layout.labels, hasLength(12));
    });

    test('has the labels on their rays, and those of the axes beside them', () {
      const center = Offset(500, 420);
      final layout = place(
        center: center,
        rect: const Rect.fromLTWH(0, 0, 1000, 840),
        pixelsPerUnit: 58,
        largest: 8,
        ringStep: 1,
      );
      expect(layout.chosenRing, 7);
      expect(layout.labels, hasLength(12));
      final byText = {for (final label in layout.labels) label.text: label};
      expect(byText['0°']!.bounds.bottom, closeTo(center.dy - 3, 1e-6));
      expect(byText['180°']!.bounds.bottom, closeTo(center.dy - 3, 1e-6));
      expect(byText['90°']!.bounds.left, closeTo(center.dx + 4, 1e-6));
      expect(byText['270°']!.bounds.left, closeTo(center.dx + 4, 1e-6));
      for (final degrees in [30, 60, 120, 210, 330]) {
        expect(
          offRay(byText['$degrees°']!.anchor, center, degrees.toDouble()),
          lessThan(1e-6),
        );
      }
    });

    test('stays large when the origin moves to an edge', () {
      final low = place(
        rect: const Rect.fromLTWH(0, 0, 2000, 1294),
        center: const Offset(907, 767),
        pixelsPerUnit: 88.9,
        ringStep: 1,
        largest: 14,
      );
      expect(low.chosenRing, greaterThanOrEqualTo(7));
      expect(texts(low), containsAll(['0°', '30°', '90°', '180°']));
      expect(texts(low), isNot(contains('270°')));

      final corner = place(
        rect: const Rect.fromLTWH(0, 0, 650, 550),
        center: const Offset(50, 500),
        pixelsPerUnit: 50,
        largest: 12,
      );
      expect(corner.chosenRing, greaterThanOrEqualTo(6));
      expect(corner.labels, isNotEmpty);
    });

    test('follows the middle of the plot when the origin leaves the view', () {
      PolarLabelLayout at(
        Offset center, {
        double smallest = 0,
        double largest = 30,
      }) => place(
        center: center,
        rect: const Rect.fromLTWH(0, 0, 1000, 1000),
        pixelsPerUnit: 50,
        smallest: smallest,
        largest: largest,
      );
      final centered = at(const Offset(500, 500));
      expect(centered.degreeStep, 30);
      expect(at(const Offset(500, 250)).chosenRing, centered.chosenRing);

      final above = at(const Offset(500, -160), smallest: 3);
      expect(above.chosenRing, 14);
      expect(above.degreeStep, 15, reason: 'there is room for more');
      expect(texts(above), containsAll(['255°', '270°', '285°']));

      final far = at(const Offset(-2500, 500), smallest: 50, largest: 70);
      expect(far.chosenRing, 64);
      expect(far.degreeStep, 5);
    });
  });

  test('a step of its own holds at every zoom', () {
    for (final (step, count) in [(45.0, 8), (30.0, 12), (15.0, 24)]) {
      final layout = place(
        step: step,
        center: const Offset(300, 300),
        rect: const Rect.fromLTWH(0, 0, 600, 600),
        pixelsPerUnit: 35,
        largest: 8,
        ringStep: 1,
      );
      expect(layout.degreeStep, step);
      expect(layout.labels, hasLength(count));
    }
    final far = place(
      step: 30,
      center: const Offset(-2500, 500),
      rect: const Rect.fromLTWH(0, 0, 1000, 1000),
      pixelsPerUnit: 50,
      smallest: 50,
      largest: 70,
    );
    expect(far.degreeStep, 30);
  });

  test('labels never overlap', () {
    final labels = place(step: 1).labels;
    expect(labels, isNotEmpty);
    for (var i = 0; i < labels.length; i++) {
      for (var j = i + 1; j < labels.length; j++) {
        expect(labels[i].bounds.overlaps(labels[j].bounds), isFalse);
      }
    }
  });

  group('a label out of view', () {
    const rect = Rect.fromLTWH(0, 0, 400, 400);

    test('is left out', () {
      expect(place(pixelsPerUnit: 60, smallest: 4).labels, isEmpty);
    });

    test('moves along its ray to the edge when it is sticky', () {
      final layout = place(sticky: true, pixelsPerUnit: 120);
      final byText = {for (final label in layout.labels) label.text: label};
      expect(byText['0°']!.bounds.right, closeTo(rect.right - 3, 1e-6));
      expect(byText['90°']!.bounds.top, closeTo(rect.top + 3, 1e-6));
      expect(byText['180°']!.bounds.left, closeTo(rect.left + 3, 1e-6));
      expect(byText['270°']!.bounds.bottom, closeTo(rect.bottom - 3, 1e-6));
      expect(
        offRay(byText['30°']!.anchor, const Offset(200, 200), 30),
        lessThan(1e-6),
      );
    });

    test('is not made sticky when its ray never enters the plot', () {
      final layout = place(
        sticky: true,
        center: const Offset(-100, 200),
        smallest: 5,
        largest: 15,
        ringStep: 5,
      );
      expect(texts(layout), contains('0°'));
      expect(texts(layout), isNot(contains('180°')));
    });
  });

  test('impossible input gives no labels', () {
    expect(place(center: const Offset(double.nan, 100)).labels, isEmpty);
    expect(place(rect: Rect.zero, sticky: true).labels, isEmpty);
    expect(
      place(rect: const Rect.fromLTWH(0, double.nan, 400, 400)).labels,
      isEmpty,
    );
    for (final step in [0.0, -1.0, 1e-300, 0.1, double.nan, double.infinity]) {
      expect(place(step: step).labels.length, lessThan(2), reason: '$step');
    }
  });

  test('the grid says whether there are labels, and how far apart', () {
    const grid = PolarGrid();
    expect(grid.showAngleLabels, isTrue);
    expect(grid.angleLabelStep, isNull);
    final other = grid.copyWith(
      showAngleLabels: false,
      angleLabelStep: 45,
      stickyAngleLabels: true,
    );
    expect(
      other,
      const PolarGrid(
        showAngleLabels: false,
        angleLabelStep: 45,
        stickyAngleLabels: true,
      ),
    );
    expect(other.copyWith(clearAngleLabelStep: true).angleLabelStep, isNull);
    expect(() => PolarGrid(angleLabelStep: 0), throwsAssertionError);
  });
}
