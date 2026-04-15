import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:convert';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'scrollsafe_local.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE usage_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            package_name TEXT,
            duration_seconds INTEGER,
            timestamp TEXT,
            is_synced INTEGER DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE metric_counters (
            id INTEGER PRIMARY KEY,
            ai_detections INTEGER DEFAULT 0,
            blocked_attempts INTEGER DEFAULT 0
          )
        ''');
        await db.insert('metric_counters', {'id': 1, 'ai_detections': 0, 'blocked_attempts': 0});
      },
    );
  }

  Future<void> logUsage(String packageName, int seconds) async {
    final db = await database;
    await db.insert('usage_logs', {
      'package_name': packageName,
      'duration_seconds': seconds,
      'timestamp': DateTime.now().toIso8601String(),
      'is_synced': 0,
    });
  }

  Future<void> incrementAiDetection() async {
    final db = await database;
    await db.rawUpdate('UPDATE metric_counters SET ai_detections = ai_detections + 1 WHERE id = 1');
  }

  Future<void> incrementBlockedAttempt() async {
    final db = await database;
    await db.rawUpdate('UPDATE metric_counters SET blocked_attempts = blocked_attempts + 1 WHERE id = 1');
  }

  Future<Map<String, dynamic>> getUnsyncedData() async {
    final db = await database;
    final logs = await db.query('usage_logs', where: 'is_synced = 0');
    final counters = await db.query('metric_counters', where: 'id = 1');
    
    return {
      'logs': logs,
      'ai_detections': counters.first['ai_detections'],
      'blocked_attempts': counters.first['blocked_attempts'],
    };
  }

  Future<void> markAsSynced(List<int> ids) async {
    final db = await database;
    await db.transaction((txn) async {
      for (var id in ids) {
        await txn.update('usage_logs', {'is_synced': 1}, where: 'id = ?', whereArgs: [id]);
      }
      // Reset counters after sync
      await txn.update('metric_counters', {'ai_detections': 0, 'blocked_attempts': 0}, where: 'id = 1');
    });
  }

  Future<void> clearSyncedLogs() async {
    final db = await database;
    await db.delete('usage_logs', where: 'is_synced = 1');
  }
}
