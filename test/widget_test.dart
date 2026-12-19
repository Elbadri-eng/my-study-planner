import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:study_planner/main.dart';
import 'package:study_planner/database_helper.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await DatabaseHelper.instance.resetDatabaseForTesting();
  });

  void expectStat(String title, String value) {
    final statCard = find.ancestor(
      of: find.text(title),
      matching: find.byType(StatCard),
    );

    expect(
      find.descendant(
        of: statCard,
        matching: find.text(value),
      ),
      findsOneWidget,
    );
  }

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const StudyPlannerApp());

    await tester.runAsync(() async {
      await DatabaseHelper.instance.getGoals();
    });

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> waitForDatabase(
    WidgetTester tester, {
    required int expectedGoals,
    required int expectedCompleted,
    required int expectedHours,
  }) async {
    var databaseUpdated = false;

    for (var attempt = 0; attempt < 40; attempt++) {
      final goals = await tester.runAsync(() async {
        return DatabaseHelper.instance.getGoals();
      });

      if (goals != null) {
        final totalHours = goals.fold<int>(
          0,
          (total, goal) => total + (goal['hours'] as int),
        );

        final completed = goals
            .where((goal) => goal['done'] == true)
            .length;

        if (goals.length == expectedGoals &&
            completed == expectedCompleted &&
            totalHours == expectedHours) {
          databaseUpdated = true;
          break;
        }
      }

      await tester.runAsync(() async {
        await Future<void>.delayed(
          const Duration(milliseconds: 50),
        );
      });
    }

    expect(
      databaseUpdated,
      isTrue,
      reason: 'Database did not reach the expected state.',
    );

    // Allow the screen to finish reloading the database records.
    for (var attempt = 0; attempt < 10; attempt++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(
          const Duration(milliseconds: 50),
        );
      });

      await tester.pump();

      final totalHoursVisible = find.descendant(
        of: find.ancestor(
          of: find.text('Total Hours'),
          matching: find.byType(StatCard),
        ),
        matching: find.text('$expectedHours'),
      );

      final completedVisible = find.descendant(
        of: find.ancestor(
          of: find.text('Completed'),
          matching: find.byType(StatCard),
        ),
        matching: find.text('$expectedCompleted'),
      );

      final remainingVisible = find.descendant(
        of: find.ancestor(
          of: find.text('Remaining'),
          matching: find.byType(StatCard),
        ),
        matching: find.text('${expectedGoals - expectedCompleted}'),
      );

      if (totalHoursVisible.evaluate().isNotEmpty &&
          completedVisible.evaluate().isNotEmpty &&
          remainingVisible.evaluate().isNotEmpty) {
        break;
      }
    }

    await tester.pumpAndSettle();

    expectStat('Total Hours', '$expectedHours');
    expectStat('Completed', '$expectedCompleted');
    expectStat(
      'Remaining',
      '${expectedGoals - expectedCompleted}',
    );
  }

  Future<void> addGoalViaForm(
    WidgetTester tester, {
    required String subject,
    required String hours,
    required int expectedGoals,
    required int expectedHours,
  }) async {
    await tester.tap(find.byKey(const Key('addGoalButton')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('subjectField')),
      subject,
    );

    await tester.enterText(
      find.byKey(const Key('hoursField')),
      hours,
    );

    await tester.tap(
      find.byKey(const Key('saveGoalButton')),
    );

    await waitForDatabase(
      tester,
      expectedGoals: expectedGoals,
      expectedCompleted: 0,
      expectedHours: expectedHours,
    );
  }

  tearDown(() {
    // Reset the test viewport.
  });

  // TEST 1: Initial screen and statistics.
  testWidgets('displays the initial goals and statistics', (tester) async {
    await openApp(tester);

    expect(find.text('My Study Planner'), findsOneWidget);
    expect(find.text('STUDY ATELIER'), findsOneWidget);
    expect(find.text('A page for the week ahead'), findsOneWidget);

    expect(find.byType(GoalCard), findsNWidgets(3));
    expect(find.byType(StatCard), findsNWidgets(3));

    expectStat('Total Hours', '15');
    expectStat('Completed', '0');
    expectStat('Remaining', '3');

    expect(find.byKey(const Key('addGoalButton')), findsOneWidget);
  });

  // TEST 2: Complete and undo a goal.
  testWidgets('completes and uncompletes a goal', (tester) async {
    await openApp(tester);

    await tester.tap(find.byType(Checkbox).first);

    await waitForDatabase(
      tester,
      expectedGoals: 3,
      expectedCompleted: 1,
      expectedHours: 15,
    );

    expect(find.text('6 hours · Completed'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);

    await waitForDatabase(
      tester,
      expectedGoals: 3,
      expectedCompleted: 0,
      expectedHours: 15,
    );
  });

  // TEST 3: Add and delete a goal.
  testWidgets('adds and deletes a goal', (tester) async {
    await openApp(tester);

    await addGoalViaForm(
      tester,
      subject: 'Computer Networks',
      hours: '3',
      expectedGoals: 4,
      expectedHours: 18,
    );

    expect(find.text('Computer Networks'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete goal').first);

    await waitForDatabase(
      tester,
      expectedGoals: 3,
      expectedCompleted: 0,
      expectedHours: 12,
    );

    expect(find.byType(GoalCard), findsNWidgets(3));
  });

  // TEST 4: Empty state and adding a goal again.
  testWidgets('shows empty state after deleting all goals', (tester) async {
    await openApp(tester);

    final expectedHours = [9, 5, 0];

    for (var index = 0; index < 3; index++) {
      await tester.tap(find.byTooltip('Delete goal').first);

      final remainingGoals = 2 - index;

      await waitForDatabase(
        tester,
        expectedGoals: remainingGoals,
        expectedCompleted: 0,
        expectedHours: expectedHours[index],
      );
    }

    expect(find.byType(GoalCard), findsNothing);
    expect(find.byType(EmptyState), findsOneWidget);

    await addGoalViaForm(
      tester,
      subject: 'Programming',
      hours: '3',
      expectedGoals: 1,
      expectedHours: 3,
    );

    expect(find.text('Programming'), findsOneWidget);
    expect(find.byType(GoalCard), findsOneWidget);
  });

  // TEST 5: Open Add Goal screen.
  testWidgets('opens the Add Goal screen', (tester) async {
    await openApp(tester);

    await tester.tap(find.byKey(const Key('addGoalButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('subjectField')), findsOneWidget);
    expect(find.byKey(const Key('hoursField')), findsOneWidget);
    expect(find.byKey(const Key('saveGoalButton')), findsOneWidget);
  });

  // TEST 6: Empty form validation.
  testWidgets('rejects an empty form', (tester) async {
    await openApp(tester);

    await tester.tap(find.byKey(const Key('addGoalButton')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('saveGoalButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('subjectField')), findsOneWidget);
    expect(find.byKey(const Key('hoursField')), findsOneWidget);
  });

  // TEST 7: Whitespace subject validation.
  testWidgets('rejects a subject containing only spaces', (tester) async {
    await openApp(tester);

    await tester.tap(find.byKey(const Key('addGoalButton')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('subjectField')),
      '     ',
    );

    await tester.enterText(
      find.byKey(const Key('hoursField')),
      '3',
    );

    await tester.tap(find.byKey(const Key('saveGoalButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('subjectField')), findsOneWidget);
  });

  // TEST 8: Invalid hours validation.
  testWidgets('rejects invalid study hours', (tester) async {
    await openApp(tester);

    await tester.tap(find.byKey(const Key('addGoalButton')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('subjectField')),
      'Programming',
    );

    await tester.enterText(
      find.byKey(const Key('hoursField')),
      'abc',
    );

    await tester.tap(find.byKey(const Key('saveGoalButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hoursField')), findsOneWidget);
  });

  // TEST 9: Add Artificial Intelligence.
  testWidgets('adds Artificial Intelligence successfully', (tester) async {
    await openApp(tester);

    await addGoalViaForm(
      tester,
      subject: 'Artificial Intelligence',
      hours: '5',
      expectedGoals: 4,
      expectedHours: 20,
    );

    expect(find.text('Artificial Intelligence'), findsOneWidget);
  });

  // TEST 10: Cancel adding a goal.
  testWidgets('cancels adding a goal using the back button', (tester) async {
    await openApp(tester);

    await tester.tap(find.byKey(const Key('addGoalButton')));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(GoalCard), findsNWidgets(3));
    expectStat('Total Hours', '15');
  });

  // TEST 11: Add, complete and delete a goal.
  testWidgets('adds, completes and deletes a goal', (tester) async {
    await openApp(tester);

    await addGoalViaForm(
      tester,
      subject: 'Cyber Security',
      hours: '4',
      expectedGoals: 4,
      expectedHours: 19,
    );

    expect(find.text('Cyber Security'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).last);

    await waitForDatabase(
      tester,
      expectedGoals: 4,
      expectedCompleted: 1,
      expectedHours: 19,
    );

    await tester.tap(
      find.widgetWithIcon(
        IconButton,
        Icons.delete_outline,
      ).last,
    );

    await waitForDatabase(
      tester,
      expectedGoals: 3,
      expectedCompleted: 0,
      expectedHours: 15,
    );

    expect(find.text('Cyber Security'), findsNothing);
  });
}