import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// 本地 SQLite：对话记录、长期记忆、每日摘要
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get db async {
    final Database? existing = _db;
    if (existing != null) return existing;
    return _open();
  }

  Future<Database> _open() async {
    final String path = p.join(await getDatabasesPath(), 'companion.db');
    final Database database = await openDatabase(
      path,
      version: 1,
      onConfigure: (Database db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE messages(
            id TEXT PRIMARY KEY,
            role TEXT NOT NULL,
            text TEXT NOT NULL,
            emotion TEXT,
            hardware TEXT,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE memories(
            id TEXT PRIMARY KEY,
            category TEXT NOT NULL,
            content TEXT NOT NULL,
            updated_at INTEGER NOT NULL,
            archived INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE summaries(
            day TEXT PRIMARY KEY,
            text TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_messages_created ON messages(created_at DESC)',
        );
        await db.execute(
          'CREATE INDEX idx_memories_updated ON memories(updated_at DESC)',
        );
      },
    );
    _db = database;
    return database;
  }

  Future<void> init() async {
    await db;
  }

  Future<void> wipe() async {
    final Database database = await db;
    await database.delete('messages');
    await database.delete('memories');
    await database.delete('summaries');
  }
}
