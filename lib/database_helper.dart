import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();

  static Database? _database;

  DatabaseHelper._init();

  // Get the database instance.
  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  // Initialize the database.
  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'study_planner.db');

    return openDatabase(path, version: 1, onCreate: _createDatabase);
  }

  // Create the goals table and insert initial goals.
  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject TEXT NOT NULL,
        hours INTEGER NOT NULL,
        done INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Initial goals: 6 + 4 + 5 = 15 hours.
    await db.insert('goals', {
      'subject': 'Mobile App Development',
      'hours': 6,
      'done': 0,
    });

    await db.insert('goals', {
      'subject': 'Database Systems',
      'hours': 4,
      'done': 0,
    });

    await db.insert('goals', {
      'subject': 'Software Engineering',
      'hours': 5,
      'done': 0,
    });
  }

  // Insert a new goal.
  Future<int> insertGoal(Map<String, dynamic> goal) async {
    final db = await database;

    return db.insert('goals', {
      'subject': goal['subject'],
      'hours': goal['hours'],
      'done': goal['done'] == true ? 1 : 0,
    });
  }

  // Retrieve all goals.
  Future<List<Map<String, dynamic>>> getGoals() async {
    final db = await database;

    final result = await db.query('goals', orderBy: 'id ASC');

    return result.map((goal) {
      return {...goal, 'done': goal['done'] == 1};
    }).toList();
  }

  // Update a goal's completion status.
  Future<int> updateGoal(int id, bool done) async {
    final db = await database;

    return db.update(
      'goals',
      {'done': done ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Delete a goal.
  Future<int> deleteGoal(int id) async {
    final db = await database;

    return db.delete('goals', where: 'id = ?', whereArgs: [id]);
  }

  // Reset the database for widget testing.
  Future<void> resetDatabaseForTesting() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }

    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'study_planner.db');

    await deleteDatabase(path);
  }
}
