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
      version: 3,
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
        if (oldVersion < 3) {
          final columns = await db.rawQuery('PRAGMA table_info(log_ibadah)');
          if (!columns.any((column) => column['name'] == 'is_tepat_waktu')) {
            await db.execute(
              'ALTER TABLE log_ibadah ADD COLUMN is_tepat_waktu '
              'INTEGER NOT NULL DEFAULT 0',
            );
          }
          if (!columns.any((column) => column['name'] == 'waktu_selesai')) {
            await db.execute(
              'ALTER TABLE log_ibadah ADD COLUMN waktu_selesai TEXT',
            );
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
        is_tepat_waktu INTEGER NOT NULL DEFAULT 0,
        waktu_selesai TEXT,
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

  Future<void> updatePrayerStatus(
    LogIbadah log, {
    required bool isCompleted,
    required bool isOnTime,
    required DateTime? completedAt,
  }) async {
    final db = await database;
    final updated = await db.update(
      'log_ibadah',
      {
        'is_selesai': isCompleted ? 1 : 0,
        'is_tepat_waktu': isCompleted && isOnTime ? 1 : 0,
        'waktu_selesai': isCompleted ? completedAt?.toIso8601String() : null,
      },
      where: log.id == null ? 'tanggal = ? AND nama_sholat = ?' : 'id = ?',
      whereArgs: log.id == null ? [log.tanggal, log.namaSholat] : [log.id],
    );
    if (updated != 1) {
      throw StateError(
        'Log ${log.namaSholat} untuk ${log.tanggal} tidak ditemukan.',
      );
    }
  }

  Future<List<DailyIbadahStat>> getDailyStats({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (endDate.isBefore(startDate)) {
      throw ArgumentError(
        'Tanggal akhir harus sama atau setelah tanggal awal.',
      );
    }
    final db = await database;
    final rows = await db.rawQuery(
      '''
        SELECT tanggal,
          SUM(CASE WHEN is_selesai = 1 THEN 1 ELSE 0 END) AS completed,
          SUM(CASE WHEN is_selesai = 1 AND is_tepat_waktu = 1 THEN 1 ELSE 0 END)
            AS on_time
        FROM log_ibadah
        WHERE tanggal BETWEEN ? AND ?
        GROUP BY tanggal
        ORDER BY tanggal ASC
      ''',
      [_dateKey(startDate), _dateKey(endDate)],
    );
    return rows.map(DailyIbadahStat.fromMap).toList(growable: false);
  }

  Future<Map<String, int>> getOnTimeSummary({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (endDate.isBefore(startDate)) {
      throw ArgumentError(
        'Tanggal akhir harus sama atau setelah tanggal awal.',
      );
    }
    final db = await database;
    final rows = await db.rawQuery(
      '''
        SELECT
          SUM(CASE WHEN is_selesai = 1 THEN 1 ELSE 0 END) AS completed,
          SUM(CASE WHEN is_selesai = 1 AND is_tepat_waktu = 1 THEN 1 ELSE 0 END)
            AS on_time
        FROM log_ibadah
        WHERE tanggal BETWEEN ? AND ?
      ''',
      [_dateKey(startDate), _dateKey(endDate)],
    );
    final row = rows.single;
    return {
      'completed': (row['completed'] as int?) ?? 0,
      'onTime': (row['on_time'] as int?) ?? 0,
    };
  }

  Future<int> getCurrentStreak({DateTime? today}) async {
    final now = today ?? DateTime.now();
    final stats = await getDailyStats(startDate: DateTime(2000), endDate: now);
    final completedByDate = {
      for (final stat in stats) stat.date: stat.completed,
    };
    var cursor = DateTime(now.year, now.month, now.day);
    if (completedByDate[_dateKey(cursor)] != prayerNames.length) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var streak = 0;
    while (completedByDate[_dateKey(cursor)] == prayerNames.length) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<void> deleteLogsForDate(String date) async {
    final db = await database;
    await db.delete('log_ibadah', where: 'tanggal = ?', whereArgs: [date]);
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class DailyIbadahStat {
  const DailyIbadahStat({
    required this.date,
    required this.completed,
    required this.onTime,
  });

  final String date;
  final int completed;
  final int onTime;

  factory DailyIbadahStat.fromMap(Map<String, Object?> map) {
    return DailyIbadahStat(
      date: map['tanggal'] as String,
      completed: (map['completed'] as int?) ?? 0,
      onTime: (map['on_time'] as int?) ?? 0,
    );
  }
}
