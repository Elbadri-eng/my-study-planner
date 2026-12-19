import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_planner/main.dart';

/// Checks the number shown inside the StatCard with the given title.
void expectStat(String title, String value) {
  expect(
    find.descendant(
      of: find.widgetWithText(StatCard, title),
      matching: find.text(value),
    ),
    findsOneWidget,
  );
}

Future<void> openApp(WidgetTester tester) async {
  // A tall screen keeps every goal on screen so taps always hit.
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StudyPlannerApp());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the Phase 1 content and correct starting statistics', (
    tester,
  ) async {
    await openApp(tester);

    expect(find.text('My Study Planner'), findsOneWidget);
    expect(find.text('Your Study Goals'), findsOneWidget);
    expect(find.byType(GoalCard), findsNWidgets(3));
    expect(find.byType(StatCard), findsNWidgets(3));
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expectStat('Total Hours', '15');
    expectStat('Completed', '0');
    expectStat('Remaining', '3');
  }, semanticsEnabled: false);

  testWidgets('completing and undoing a goal updates statistics', (
    tester,
  ) async {
    await openApp(tester);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expectStat('Total Hours', '15');
    expectStat('Completed', '1');
    expectStat('Remaining', '2');
    expect(find.text('6 hours · Completed'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expectStat('Completed', '0');
    expectStat('Remaining', '3');
  }, semanticsEnabled: false);

  testWidgets('adding and deleting goals update statistics', (tester) async {
    await openApp(tester);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Computer Networks'), findsOneWidget);
    expectStat('Total Hours', '18');
    expectStat('Remaining', '4');

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();
    expect(find.byType(GoalCard), findsNWidgets(3));
    expectStat('Total Hours', '12');
    expectStat('Remaining', '3');
  }, semanticsEnabled: false);

  testWidgets('empty state shows zeros and disappears after adding', (
    tester,
  ) async {
    await openApp(tester);

    while (find.byIcon(Icons.delete_outline).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
    }
    expect(find.text('A fresh page awaits'), findsOneWidget);
    expectStat('Total Hours', '0');
    expectStat('Completed', '0');
    expectStat('Remaining', '0');

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('A fresh page awaits'), findsNothing);
    expect(find.byType(GoalCard), findsOneWidget);
    expectStat('Total Hours', '3');
    expectStat('Remaining', '1');
  }, semanticsEnabled: false);
}
