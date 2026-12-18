import 'package:sqflite/sqflite.dart';

import '../../core/utils/financial_day.dart';
import '../database/database.dart';
import '../models/models.dart';
class CacheRepo {
  final AppDatabase db;
  CacheRepo(this.db);

  Future<DailyPerformance?> forDay(DateTime date, {int cutoffHour = 3}) async {
    final k = FinancialDay.key(date, cutoffHour: cutoffHour);
    final rows = await (await db.database).query(
      'daily_performance_cache',
      where: 'date = ?',
      whereArgs: [DateTime(k.year, k.month, k.day).toIso8601String()],
    );
    if (rows.isEmpty) return null;
    return DailyPerformance.fromRow(rows.first);
  }

  Future<List<DailyPerformance>> forMonth(
    DateTime month, {
    int cutoffHour = 3,
  }) async {
    final start = FinancialDay.startOfMonth(month, cutoffHour: cutoffHour);
    final end = FinancialDay.endOfMonth(month, cutoffHour: cutoffHour);
    final rows = await (await db.database).query(
      'daily_performance_cache',
      where: 'date >= ? AND date <= ?',
      whereArgs: [
        DateTime(start.year, start.month, start.day).toIso8601String(),
        DateTime(end.year, end.month, end.day).toIso8601String(),
      ],
      orderBy: 'date ASC',
    );
    return rows.map(DailyPerformance.fromRow).toList();
  }

  Future<void> upsert(DailyPerformance d) async {
    await (await db.database).insert(
      'daily_performance_cache',
      d.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<DailyPerformance>> rangeInclusive(
    DateTime start,
    DateTime end, {
    int cutoffHour = 3,
  }) async {
    final s = FinancialDay.key(start, cutoffHour: cutoffHour);
    final e = FinancialDay.key(end, cutoffHour: cutoffHour);
    final rows = await (await db.database).query(
      'daily_performance_cache',
      where: 'date >= ? AND date <= ?',
      whereArgs: [s.toIso8601String(), e.toIso8601String()],
      orderBy: 'date ASC',
    );
    return rows.map(DailyPerformance.fromRow).toList();
  }

  Future<List<DailyPerformance>> all({int cutoffHour = 3}) async {
    final rows = await (await db.database).query('daily_performance_cache');
    return rows.map(DailyPerformance.fromRow).toList();
  }
}
