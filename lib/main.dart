import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'auth/auth_screen.dart';
import 'auth/auth_service.dart';
import 'database_helper.dart';
import 'firebase_options.dart';
import 'services/firestore_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Configure SQLite for Chrome.
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  runApp(const StudyPlannerApp());
}

// --------------------------------------------------
// STUDY ATELIER COLORS
// --------------------------------------------------

const Color warmPaper = Color(0xFFF5F1E8);
const Color deepInk = Color(0xFF252B29);
const Color oxblood = Color(0xFF783D46);
const Color mutedSage = Color(0xFF89947A);
const Color antiqueBrass = Color(0xFFB49A69);
const Color softWhite = Color(0xFFFFFCF6);

// --------------------------------------------------
// APPLICATION
// --------------------------------------------------

class StudyPlannerApp extends StatelessWidget {
  const StudyPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Study Planner',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: warmPaper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: oxblood,
          surface: warmPaper,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: warmPaper,
          foregroundColor: deepInk,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

// --------------------------------------------------
// AUTHENTICATION GATE
// --------------------------------------------------

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService().authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: oxblood)),
          );
        }

        if (snapshot.hasData) {
          return const HomeScreen();
        }

        return const AuthScreen();
      },
    );
  }
}

// --------------------------------------------------
// HOME SCREEN
// --------------------------------------------------

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  // Real-time Firestore subscription.
  StreamSubscription<List<Map<String, dynamic>>>? _goalsSubscription;

  List<Map<String, dynamic>> goals = [];

  bool isLoading = true;
  bool isImporting = false;
  bool defaultsImported = false;

  @override
  void initState() {
    super.initState();

    // Listen for real-time Firestore changes.
    _goalsSubscription = _firestoreService.watchGoals().listen(
      (updatedGoals) {
        if (!mounted) return;

        setState(() {
          goals = updatedGoals;
          isLoading = false;
        });
      },
      onError: (error) {
        if (!mounted) return;

        setState(() {
          isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load cloud goals: $error')),
        );
      },
    );

    checkDefaultGoals();
  }

  // Check whether default goals have been imported.
  Future<void> checkDefaultGoals() async {
    try {
      final imported = await _firestoreService.areDefaultGoalsImported();

      if (!mounted) return;

      setState(() {
        defaultsImported = imported;
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not check imported goals: $error')),
      );
    }
  }

  // Cancel Firestore subscription when screen closes.
  @override
  void dispose() {
    _goalsSubscription?.cancel();
    super.dispose();
  }

  // Manually import default goals from SQLite.
  Future<void> importDefaultGoals() async {
    setState(() {
      isImporting = true;
    });

    try {
      // Read existing local goals.
      final localGoals = await DatabaseHelper.instance.getGoals();

      // Import them into the current user's Firestore collection.
      await _firestoreService.migrateDefaultGoals(localGoals);

      // Refresh import-button status.
      await checkDefaultGoals();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Default goals imported successfully!')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Import failed: $error')));
    } finally {
      if (mounted) {
        setState(() {
          isImporting = false;
        });
      }
    }
  }

  // Calculate total study hours.
  int get totalHours {
    return goals.fold<int>(
      0,
      (total, goal) => total + (goal['hours'] as num).toInt(),
    );
  }

  // Calculate completed goals.
  int get completedGoals {
    return goals.where((goal) => goal['done'] == true).length;
  }

  // Calculate remaining goals.
  int get remainingGoals {
    return goals.where((goal) => goal['done'] == false).length;
  }

  // Add a goal to Firestore.
  // The real-time stream updates the dashboard automatically.
  Future<void> addGoal(String subject, int hours) async {
    try {
      await _firestoreService.addGoal(subject: subject, hours: hours);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not add goal: $error')));
    }
  }

  // Change a goal's completion status.
  Future<void> toggleGoal(String id, bool done) async {
    try {
      await _firestoreService.updateGoal(goalId: id, done: done);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not update goal: $error')));
    }
  }

  // Delete a goal.
  Future<void> deleteGoal(String id) async {
    try {
      await _firestoreService.deleteGoal(id);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not delete goal: $error')));
    }
  }

  // Open the add-goal screen.
  Future<void> openAddGoalScreen() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (context) => const AddGoalScreen()),
    );

    if (result == null) return;

    await addGoal(result['subject'] as String, result['hours'] as int);
  }

  // Sign out the current user.
  Future<void> signOut() async {
    try {
      await AuthService().logout();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not sign out: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Study Planner',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.3),
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: signOut,
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        key: const Key('addGoalButton'),
        onPressed: openAddGoalScreen,
        backgroundColor: oxblood,
        foregroundColor: softWhite,
        child: const Icon(Icons.add),
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: oxblood))
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                children: [
                  const JournalHeader(),

                  const SizedBox(height: 30),

                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          title: 'Total Hours',
                          value: totalHours.toString(),
                          icon: Icons.schedule,
                          color: antiqueBrass,
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: StatCard(
                          title: 'Completed',
                          value: completedGoals.toString(),
                          icon: Icons.check_circle_outline,
                          color: mutedSage,
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: StatCard(
                          title: 'Remaining',
                          value: remainingGoals.toString(),
                          icon: Icons.pending_actions,
                          color: oxblood,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 35),

                  const GoalsHeading(),

                  const SizedBox(height: 15),

                  // Manual SQLite-to-Firestore import button.
                  if (!defaultsImported) ...[
                    OutlinedButton.icon(
                      onPressed: isImporting ? null : importDefaultGoals,
                      icon: isImporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(
                        isImporting ? 'Importing...' : 'Import Default Goals',
                      ),
                    ),

                    const SizedBox(height: 15),
                  ],

                  if (goals.isEmpty)
                    const EmptyState()
                  else
                    ...goals.map((goal) {
                      final goalId = goal['id'] as String;

                      return GoalCard(
                        key: ValueKey(goalId),
                        goal: goal,
                        onToggle: (done) {
                          toggleGoal(goalId, done);
                        },
                        onDelete: () {
                          deleteGoal(goalId);
                        },
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

// --------------------------------------------------
// JOURNAL HEADER
// --------------------------------------------------

class JournalHeader extends StatelessWidget {
  const JournalHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'STUDY ATELIER',
          style: TextStyle(
            color: oxblood,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 3,
          ),
        ),

        const SizedBox(height: 10),

        const Text(
          'Your time. Your discipline. Your progress.',
          style: TextStyle(color: deepInk, fontSize: 15),
        ),
      ],
    );
  }
}

// --------------------------------------------------
// STATISTICS CARD
// --------------------------------------------------

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      decoration: BoxDecoration(
        color: softWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: antiqueBrass.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),

          const SizedBox(height: 8),

          Text(
            value,
            style: const TextStyle(
              color: deepInk,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: deepInk, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// GOALS HEADING
// --------------------------------------------------

class GoalsHeading extends StatelessWidget {
  const GoalsHeading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'A page for the week ahead',
          style: TextStyle(
            color: deepInk,
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),

        SizedBox(height: 7),

        Text(
          'Small steps, consistent progress.',
          style: TextStyle(color: mutedSage, fontSize: 14),
        ),
      ],
    );
  }
}

// --------------------------------------------------
// GOAL CARD
// --------------------------------------------------

class GoalCard extends StatelessWidget {
  final Map<String, dynamic> goal;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  const GoalCard({
    super.key,
    required this.goal,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDone = goal['done'] == true;

    // Firestore numbers can be int or double.
    final int hours = (goal['hours'] as num).toInt();

    return Entrance(
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: softWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: antiqueBrass.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Checkbox(
              value: isDone,
              activeColor: mutedSage,
              onChanged: (value) {
                onToggle(value ?? false);
              },
            ),

            const SizedBox(width: 8),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    goal['subject'] as String,
                    style: TextStyle(
                      color: deepInk,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      decoration: isDone
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    '$hours hours · ${isDone ? 'Completed' : 'In progress'}',
                    style: const TextStyle(color: mutedSage, fontSize: 12),
                  ),
                ],
              ),
            ),

            IconButton(
              tooltip: 'Delete goal',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, color: oxblood),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// EMPTY STATE
// --------------------------------------------------

class EmptyState extends StatelessWidget {
  const EmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: softWhite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        children: [
          Icon(Icons.menu_book_outlined, color: antiqueBrass, size: 45),

          SizedBox(height: 12),

          Text(
            'Your page is waiting.',
            style: TextStyle(
              color: deepInk,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),

          SizedBox(height: 6),

          Text(
            'Add a study goal to get started.',
            textAlign: TextAlign.center,
            style: TextStyle(color: mutedSage, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// ENTRANCE ANIMATION
// --------------------------------------------------

class Entrance extends StatelessWidget {
  final Widget child;

  const Entrance({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return child;
  }
}

// --------------------------------------------------
// ADD GOAL SCREEN
// --------------------------------------------------

class AddGoalScreen extends StatefulWidget {
  const AddGoalScreen({super.key});

  @override
  State<AddGoalScreen> createState() => _AddGoalScreenState();
}

class _AddGoalScreenState extends State<AddGoalScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _subjectController = TextEditingController();

  final TextEditingController _hoursController = TextEditingController();

  @override
  void dispose() {
    _subjectController.dispose();
    _hoursController.dispose();

    super.dispose();
  }

  void saveGoal() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final subject = _subjectController.text.trim();
    final hours = int.parse(_hoursController.text.trim());

    Navigator.pop(context, {'subject': subject, 'hours': hours});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Study Goal')),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),

          child: Form(
            key: _formKey,

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Make room for progress.',
                  style: TextStyle(
                    color: deepInk,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'Add a subject and plan your study hours.',
                  style: TextStyle(color: mutedSage, fontSize: 14),
                ),

                const SizedBox(height: 30),

                TextFormField(
                  key: const Key('subjectField'),
                  controller: _subjectController,
                  decoration: const InputDecoration(
                    labelText: 'Subject',
                    hintText: 'e.g. Computer Networks',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a subject';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 20),

                TextFormField(
                  key: const Key('hoursField'),
                  controller: _hoursController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Hours per week',
                    hintText: 'e.g. 5',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter study hours';
                    }

                    final hours = int.tryParse(value.trim());

                    if (hours == null || hours <= 0) {
                      return 'Enter a valid number of hours';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 30),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    key: const Key('saveGoalButton'),
                    onPressed: saveGoal,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: oxblood,
                      foregroundColor: softWhite,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text('Save Goal'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
