import 'package:flutter/material.dart';

void main() => runApp(const StudyPlannerApp());

// The Study Atelier colour system.
const warmPaper = Color(0xFFF5F1E8);
const deepInk = Color(0xFF252B29);
const oxblood = Color(0xFF783D46);
const mutedSage = Color(0xFF89947A);
const antiqueBrass = Color(0xFFB49A69);
const softWhite = Color(0xFFFFFCF6);

const serif = 'DM Serif Display';
const sans = 'DM Sans';

// Shared style for the small uppercase labels.
const labelStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w600,
  letterSpacing: 1.5,
  color: deepInk,
);

class StudyPlannerApp extends StatelessWidget {
  const StudyPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    // STATIC: MaterialApp with the app-wide theme.
    return MaterialApp(
      title: 'My Study Planner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: sans,
        scaffoldBackgroundColor: warmPaper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: oxblood,
          primary: oxblood,
          surface: warmPaper,
          onSurface: deepInk,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // LOGIC: The study goals, held in memory only.
  final List<Map<String, dynamic>> goals = [
    {'subject': 'Mobile App Development', 'hours': 6, 'done': false},
    {'subject': 'Database Systems', 'hours': 4, 'done': false},
    {'subject': 'Software Engineering', 'hours': 5, 'done': false},
  ];

  // LOGIC: Sample goals that the add button cycles through.
  static const samples = [
    {'subject': 'Computer Networks', 'hours': 3},
    {'subject': 'Operating Systems', 'hours': 4},
    {'subject': 'Web Technologies', 'hours': 2},
  ];
  int nextSample = 0;

  // LOGIC: Goals that still need to play their entrance animation.
  late final Set<Map<String, dynamic>> entering = {...goals};

  // LOGIC: Statistics are calculated from the goals list every time they are
  // needed. They are never stored, so they cannot get out of date.
  int get totalHours {
    return goals.fold<int>(0, (sum, goal) => sum + (goal['hours'] as int));
  }

  int get completedGoals {
    return goals.where((goal) => goal['done'] == true).length;
  }

  int get remainingGoals {
    return goals.where((goal) => goal['done'] == false).length;
  }

  /// LOGIC: Adds the next sample goal.
  void addGoal() {
    final sample = samples[nextSample % samples.length];
    final goal = <String, dynamic>{...sample, 'done': false};
    setState(() {
      goals.add(goal);
      entering.add(goal);
      nextSample++;
    });
    // The new card may be below the screen edge, so confirm the action.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Added ${goal['subject']}')));
  }

  /// LOGIC: Marks a goal as done or not done.
  void toggleGoal(Map<String, dynamic> goal) {
    setState(() => goal['done'] = !(goal['done'] as bool));
  }

  /// LOGIC: Removes a goal at once, so the statistics change with it.
  void deleteGoal(Map<String, dynamic> goal) {
    setState(() {
      goals.remove(goal);
      entering.remove(goal);
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Removed ${goal['subject']}')));
  }

  /// STATIC: Row of three StatCards sharing the width evenly.
  Widget buildStatistics() {
    return Entrance(
      order: 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 28),
        // Not "stretch": a list item has unlimited height, so stretching
        // the cards vertically would cause a layout error.
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: StatCard(
                title: 'Total Hours',
                value: totalHours,
                icon: Icons.schedule,
                accent: oxblood,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatCard(
                title: 'Completed',
                value: completedGoals,
                icon: Icons.check_circle_outline,
                accent: mutedSage,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatCard(
                title: 'Remaining',
                value: remainingGoals,
                icon: Icons.hourglass_empty,
                accent: antiqueBrass,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final noMotion = MediaQuery.of(context).disableAnimations;

    // STATIC: Scaffold, the basic page layout.
    return Scaffold(
      // STATIC: AppBar with the app title.
      appBar: AppBar(
        backgroundColor: warmPaper,
        foregroundColor: deepInk,
        title: const Text(
          'My Study Planner',
          style: TextStyle(fontFamily: serif, fontSize: 24),
        ),
        // A thin brass rule, like the header of a journal.
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: antiqueBrass),
        ),
      ),
      // STATIC: Scrollable content, centred on wide screens.
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            // CONNECTION: The goals data is turned into widgets here.
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 96),
              // Items 0-2 are the header, statistics and heading.
              // An empty list shows one message after them.
              itemCount: goals.isEmpty ? 4 : goals.length + 3,
              itemBuilder: (context, index) {
                if (index == 0) return const JournalHeader();
                if (index == 1) return buildStatistics();
                if (index == 2) return const GoalsHeading();
                if (goals.isEmpty) return const EmptyState();

                final goalIndex = index - 3;
                final goal = goals[goalIndex];
                final delay = ((goalIndex + 1) * 0.12).clamp(0.0, 0.5);

                // STATIC: Fades a new card in. Existing cards are unchanged.
                return TweenAnimationBuilder<double>(
                  key: ObjectKey(goal),
                  tween: Tween(
                    begin: entering.contains(goal) && !noMotion ? 0 : 1,
                    end: 1,
                  ),
                  duration: noMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 600),
                  curve: Interval(delay, 1, curve: Curves.easeOutCubic),
                  onEnd: () => entering.remove(goal),
                  builder: (context, value, child) => Opacity(
                    opacity: value,
                    alwaysIncludeSemantics: true,
                    child: Transform.translate(
                      offset: Offset(0, 16 * (1 - value)),
                      child: child,
                    ),
                  ),
                  // CONNECTION: Card actions call the logic functions.
                  child: GoalCard(
                    number: '${goalIndex + 1}'.padLeft(2, '0'),
                    subject: goal['subject'] as String,
                    hours: goal['hours'] as int,
                    done: goal['done'] as bool,
                    onToggle: () => toggleGoal(goal),
                    onDelete: () => deleteGoal(goal),
                  ),
                );
              },
            ),
          ),
        ),
      ),
      // STATIC: Floating button. It adds a sample goal.
      floatingActionButton: FloatingActionButton(
        onPressed: addGoal,
        tooltip: 'Add goal',
        backgroundColor: oxblood,
        foregroundColor: softWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// One reusable statistic: icon, animated number and title.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String title;
  final int value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final noMotion = MediaQuery.of(context).disableAnimations;

    // STATIC: Card with an accent rule, icon, number and title.
    return Card(
      color: softWhite,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: antiqueBrass.withAlpha(100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 3, color: accent),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: accent),
                const SizedBox(height: 8),
                // The number counts up or down to its new value.
                TweenAnimationBuilder<double>(
                  tween: Tween(end: value.toDouble()),
                  duration: noMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 500),
                  curve: Curves.easeOut,
                  builder: (context, number, _) => Text(
                    '${number.round()}',
                    style: const TextStyle(fontFamily: serif, fontSize: 30),
                  ),
                ),
                // FittedBox shrinks long titles instead of overflowing.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The journal introduction shown above the goals.
class JournalHeader extends StatelessWidget {
  const JournalHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        // STATIC: Journal header with brand, week and main heading.
        Entrance(
          order: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Wrap moves the week to a new line on narrow screens.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                runSpacing: 8,
                children: [
                  Text('STUDY ATELIER', style: labelStyle),
                  Text('WEEK 01 · DECEMBER 2026', style: labelStyle),
                ],
              ),
              SizedBox(height: 16),
              Text(
                'A page for the week ahead',
                style: TextStyle(
                  fontFamily: serif,
                  fontSize: 32,
                  height: 1.15,
                  color: oxblood,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Your time. Your discipline. Your progress.',
                style: TextStyle(fontSize: 16),
              ),
              SizedBox(height: 20),
              Divider(height: 1, color: antiqueBrass),
              SizedBox(height: 24),
            ],
          ),
        ),
      ],
    );
  }
}

/// The "Your Study Goals" heading above the list.
class GoalsHeading extends StatelessWidget {
  const GoalsHeading({super.key});

  @override
  Widget build(BuildContext context) {
    // STATIC: Study goals heading and supporting label.
    return Entrance(
      order: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Study Goals',
            style: TextStyle(fontFamily: serif, fontSize: 24),
          ),
          SizedBox(height: 4),
          Text('YOUR PLANNED SESSIONS', style: labelStyle),
          SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Shown when every goal has been deleted.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    // STATIC: Empty-list message.
    return const Entrance(
      order: 0,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Icon(Icons.menu_book_outlined, size: 56, color: antiqueBrass),
            SizedBox(height: 16),
            Text(
              'A fresh page awaits',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: serif, fontSize: 26, color: oxblood),
            ),
            SizedBox(height: 8),
            Text(
              'Your study list is empty. Add a new goal to begin again.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

/// One study goal: its number, subject and planned hours.
class GoalCard extends StatelessWidget {
  const GoalCard({
    super.key,
    required this.number,
    required this.subject,
    required this.hours,
    required this.done,
    required this.onToggle,
    required this.onDelete,
  });

  final String number;
  final String subject;
  final int hours;
  final bool done;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  // Each card takes its accent from its number.
  Color get accent =>
      const [oxblood, mutedSage, antiqueBrass][(int.parse(number) - 1) % 3];

  @override
  Widget build(BuildContext context) {
    // STATIC: Card holding a ListTile.
    return Card(
      color: softWhite,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: antiqueBrass.withAlpha(100)),
      ),
      child: ListTile(
        onTap: onToggle,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        // STATIC: Numbered marker framed in the subject's accent colour.
        leading: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: accent, width: 2),
          ),
          child: Text(
            number,
            style: const TextStyle(fontFamily: serif, fontSize: 18),
          ),
        ),
        // The line fades in by animating its colour.
        title: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 300),
          style: TextStyle(
            fontFamily: sans,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: deepInk,
            decoration: TextDecoration.lineThrough,
            decorationColor: done ? deepInk : deepInk.withAlpha(0),
            decorationThickness: 2,
          ),
          child: Text(subject),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          // STATIC: Hours and completion status.
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Row(
              key: ValueKey(done),
              children: [
                Icon(
                  done ? Icons.check_circle : Icons.schedule,
                  size: 16,
                  color: accent,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    done ? '$hours hours · Completed' : '$hours hours planned',
                    style: const TextStyle(fontSize: 14, color: deepInk),
                  ),
                ),
              ],
            ),
          ),
        ),
        // STATIC: Checkbox and delete button.
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(value: done, onChanged: (_) => onToggle()),
            IconButton(
              onPressed: onDelete,
              tooltip: 'Delete $subject',
              icon: const Icon(Icons.delete_outline, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades and lifts its child into place once, later for a higher [order].
/// TweenAnimationBuilder runs the animation, so no StatefulWidget is needed.
class Entrance extends StatelessWidget {
  const Entrance({super.key, required this.order, required this.child});

  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Skip the motion if the user has turned animations off.
    if (MediaQuery.of(context).disableAnimations) return child;

    // STATIC: Entrance animation wrapper.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 800),
      // Interval delays the start of each later item.
      curve: Interval(order * 0.12, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, value, child) => Opacity(
        opacity: value,
        alwaysIncludeSemantics: true,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}
