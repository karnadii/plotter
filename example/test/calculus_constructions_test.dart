// Every tab of the calculus/constructions
// showcase must render, switch, and react to the shared parameter slider.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter_example/pages/calculus_constructions_page.dart';

void main() {
  Future<void> pumpPage(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: CalculusConstructionsPage()),
    );
    await tester.pump();
    await tester.pump();
  }

  group('Calculus & Constructions showcase', () {
    testWidgets('derivatives tab renders the plot and calculus formula', (
      tester,
    ) async {
      await pumpPage(tester);
      expect(find.text('Calculus & Constructions'), findsOneWidget);
      expect(find.byType(Plot), findsOneWidget);
      expect(find.textContaining('deriv()'), findsOneWidget);
      expect(find.textContaining('integral()'), findsOneWidget);
    });

    testWidgets('every tab switches its formula and keeps the plot', (
      tester,
    ) async {
      await pumpPage(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Area between'));
      await tester.pump();
      expect(find.textContaining('∫ from -3 to 3'), findsOneWidget);
      expect(find.byType(Plot), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Construction'));
      await tester.pump();
      expect(find.textContaining('circle(O'), findsOneWidget);
      expect(find.textContaining('∠(A,O,B)'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'ODE field'));
      await tester.pump();
      expect(find.textContaining("y' = x − 1.0·y"), findsOneWidget);
      expect(find.byType(Plot), findsOneWidget);
    });

    testWidgets(
      'Riemann, list-family and intersection tabs render live scenes',
      (tester) async {
        await pumpPage(tester);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Riemann'));
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('Riemann midpoint Σ'), findsOneWidget);
        expect(find.textContaining('n = 12'), findsOneWidget);
        expect(find.byType(Plot), findsOneWidget);

        await tester.tap(find.widgetWithText(ChoiceChip, 'List family'));
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('[k*x for k=1..5]'), findsOneWidget);
        expect(find.textContaining('1*x'), findsWidgets);
        expect(find.textContaining('5*x'), findsWidgets);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Intersections'));
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('line y=0 ∩ circle'), findsOneWidget);
        expect(find.byType(Plot), findsOneWidget);
      },
    );

    testWidgets('Riemann sum changes when the parameter slider moves', (
      tester,
    ) async {
      await pumpPage(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Riemann'));
      await tester.pump();
      final before = tester
          .widget<Text>(find.textContaining('Riemann midpoint Σ'))
          .data!;
      final slider = find.byKey(const ValueKey('parameter-a-slider'));
      await tester.drag(slider, const Offset(90, 0));
      await tester.pump();
      await tester.pump();
      final after = tester
          .widget<Text>(find.textContaining('Riemann midpoint Σ'))
          .data!;
      expect(after, isNot(before));
    });

    testWidgets('a11y hint and spoken series kinds are present', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPage(tester);
      expect(find.byKey(const ValueKey('a11y-hint')), findsOneWidget);

      SemanticsNode dataArea() => tester.getSemantics(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.container &&
              (widget.properties.label?.contains('Plot') ?? false),
        ),
      );
      expect(dataArea().value, contains('Function:'));

      await tester.tap(find.widgetWithText(ChoiceChip, 'Area between'));
      await tester.pump();
      await tester.pump();
      expect(dataArea().value, contains('Region:'));
      handle.dispose();
    });

    testWidgets('parameter slider updates the readout and formula', (
      tester,
    ) async {
      await pumpPage(tester);
      final readout = find.byKey(const ValueKey('parameter-a-value'));
      expect(readout, findsOneWidget);
      expect(tester.widget<Text>(readout).data, '1.0');

      final slider = find.byKey(const ValueKey('parameter-a-slider'));
      expect(slider, findsOneWidget);
      await tester.drag(slider, const Offset(90, 0));
      await tester.pump();
      await tester.pump();

      final updated = tester.widget<Text>(readout).data;
      expect(updated, isNot('1.0'), reason: 'slider must move parameter a');
      expect(find.textContaining('a·sin(x)'), findsOneWidget);
    });
  });
}
