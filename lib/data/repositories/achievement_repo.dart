import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';
import '../database/database.dart';
import '../models/models.dart';
class AchievementRepo {
  final AppDatabase db;
  AchievementRepo(this.db);

  Future<List<EarnedAchievement>> all() async {
    final rows = await (await db.database).query(
      'user_achievements',
      orderBy: 'earned_at DESC',
    );
    return rows.map(EarnedAchievement.fromRow).toList();
  }

  Future<bool> has(String id) async {
    final rows = await (await db.database).query(
      'user_achievements',
      where: 'achievement_id = ?',
      whereArgs: [id],
    );
    return rows.isNotEmpty;
  }

  Future<void> award(String id, DateTime at) async {
    await (await db.database).insert('user_achievements', {
      'achievement_id': id,
      'earned_at': at.toIso8601String(),
    });
  }
}

class EarnedAchievementsNotifier
    extends AsyncNotifier<List<EarnedAchievement>> {
  @override
  Future<List<EarnedAchievement>> build() async {
    final repo = ref.watch(achievementRepoProvider);
    return repo.all();
  }

  Future<void> refresh() async {
    final repo = ref.read(achievementRepoProvider);
    state = AsyncData(await repo.all());
  }
}
