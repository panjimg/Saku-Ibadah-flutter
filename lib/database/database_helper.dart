import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/log_ibadah_model.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static const prayerNames = ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'];

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final databasePath = await getDatabasesPath();
    _database = await openDatabase(
      join(databasePath, 'saku_ibadah.db'),
      version: 2,
      onCreate: (db, version) async {
        await _createLogTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          final tables = await db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
            ['log_ibadah'],
          );
          if (tables.isEmpty) {
            await _createLogTable(db);
          } else {
            final columns = await db.rawQuery('PRAGMA table_info(log_ibadah)');
            if (!columns.any((column) => column['name'] == 'catatan')) {
              await db.execute(
                "ALTER TABLE log_ibadah "
                "ADD COLUMN catatan TEXT NOT NULL DEFAULT ''",
              );
            }
          }
        }
      },
    );
    return _database!;
  }

  Future<void> _createLogTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE log_ibadah (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tanggal TEXT NOT NULL,
        nama_sholat TEXT NOT NULL,
        is_selesai INTEGER NOT NULL DEFAULT 0,
        catatan TEXT NOT NULL DEFAULT '',
        UNIQUE(tanggal, nama_sholat)
      )
    ''');
  }

  Future<List<LogIbadah>> ensureDailyLogs(String date) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final prayerName in prayerNames) {
        await txn.insert('log_ibadah', {
          'tanggal': date,
          'nama_sholat': prayerName,
          'is_selesai': 0,
          'catatan': '',
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
    return getLogsForDate(date);
  }

  Future<List<LogIbadah>> getLogsForDate(String date) async {
    final db = await database;
    final rows = await db.query(
      'log_ibadah',
      where: 'tanggal = ?',
      whereArgs: [date],
      orderBy: 'id ASC',
    );
    return rows.map(LogIbadah.fromMap).toList(growable: false);
  }

  Future<void> updateLog(LogIbadah log) async {
    final db = await database;
    final updated = await db.update(
      'log_ibadah',
      {'is_selesai': log.isSelesai ? 1 : 0, 'catatan': log.catatan},
      where: log.id == null ? 'tanggal = ? AND nama_sholat = ?' : 'id = ?',
      whereArgs: log.id == null ? [log.tanggal, log.namaSholat] : [log.id],
    );
    if (updated != 1) {
      throw StateError(
        'Log ${log.namaSholat} untuk ${log.tanggal} tidak ditemukan.',
      );
    }
  }

  Future<void> deleteLogsForDate(String date) async {
    final db = await database;
    await db.delete('log_ibadah', where: 'tanggal = ?', whereArgs: [date]);
  }
}
