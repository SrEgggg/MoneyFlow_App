import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../providers.dart';
import '../database/database.dart';
import '../models/models.dart';
class StreakRepo {
  final AppDatabase db;
  StreakRepo(this.db);

  Future<List<StreakRecord>> all() async {
    final rows = await (await db.database).query('streaks');
    return rows.map(StreakRecord.fromRow).toList();
  }

  Future<StreakRecord?> byId(String id) async {
    final rows = await (await db.database).query(
      'streaks',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    return StreakRecord.fromRow(rows.first);
  }

  Future<void> upsert(StreakRecord s) async {
    await (await db.database).insert(
      'streaks',
      s.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

class StreaksNotifier extends AsyncNotifier<List<StreakRecord>> {
  @override
  Future<List<StreakRecord>> build() async {
    final now = ref.watch(activityClockProvider).valueOrNull ?? DateTime.now();
    final activity = await ref.watch(activityProvider.future);
    return activity.streaks(now);
  }

  Future<void> refresh() async {
    state = AsyncData(
      (await ref.read(activityProvider.future)).streaks(DateTime.now()),
    );
  }
}
