
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get the current user's ID.
  String get _userId {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    return user.uid;
  }

  // Reference to the current user's goals collection.
  CollectionReference<Map<String, dynamic>> get _goalsCollection {
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('goals');
  }

  // Add a new study goal.
  Future<void> addGoal({
    required String subject,
    required int hours,
  }) async {
    await _goalsCollection.add({
      'subject': subject,
      'hours': hours,
      'done': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Migrate the three default goals from SQLite.
  Future<void> migrateDefaultGoals(
    List<Map<String, dynamic>> localGoals,
  ) async {
    final defaultIds = {
      'Mobile App Development': 'default_mobile_app_development',
      'Database Systems': 'default_database_systems',
      'Software Engineering': 'default_software_engineering',
    };

    final batch = _firestore.batch();

    for (final goal in localGoals) {
      final subject = goal['subject'] as String;
      final goalId = defaultIds[subject];

      // Import only the three original default goals.
      if (goalId == null) continue;

      final reference = _goalsCollection.doc(goalId);
      final existingGoal = await reference.get();

      // Never overwrite an existing Firestore goal.
      if (!existingGoal.exists) {
        batch.set(reference, {
          'subject': subject,
          'hours': goal['hours'],
          'done': goal['done'] == true,
          'createdAt': FieldValue.serverTimestamp(),
          'source': 'default_migration',
        });
      }
    }

    await batch.commit();
  }

    // Check whether all default goals have been imported.
  Future<bool> areDefaultGoalsImported() async {
    final defaultIds = [
      'default_mobile_app_development',
      'default_database_systems',
      'default_software_engineering',
    ];

    for (final id in defaultIds) {
      final document = await _goalsCollection.doc(id).get();

      if (!document.exists) {
        return false;
      }
    }

    return true;
  }

  // Get all study goals.
  Future<List<Map<String, dynamic>>> getGoals() async {
    final snapshot = await _goalsCollection
        .orderBy('createdAt')
        .get();

    return snapshot.docs.map((doc) {
      return {
        'id': doc.id,
        ...doc.data(),
      };
    }).toList();
  }

  // Update goal completion status.
  Future<void> updateGoal({
    required String goalId,
    required bool done,
  }) async {
    await _goalsCollection.doc(goalId).update({
      'done': done,
    });
  }

  // Delete a study goal.
  Future<void> deleteGoal(String goalId) async {
    await _goalsCollection.doc(goalId).delete();
  }

  // Listen to goals in real time.
  Stream<List<Map<String, dynamic>>> watchGoals() {
    return _goalsCollection
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return {
          'id': doc.id,
          ...doc.data(),
        };
      }).toList();
    });
  }
}
