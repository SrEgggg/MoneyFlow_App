import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../providers.dart';
import '../database/database.dart';
import '../models/models.dart';
import 'repositories.dart';
class SettingsRepo {
  final AppDatabase db;
  SettingsRepo(this.db);

  Future<SettingsRecord> load() async {
    final raw = await (await db.database).query('settings', where: 'id = 1');
    if (raw.isEmpty) {
      // First-run safety net. The FirstRunInitializer normally inserts this
      // row, but if the DB was wiped mid-session, recreate the default.
      const defaultRec = SettingsRecord(
        displayName: 'there',
        cutoffHour: 3,
        currency: 'PHP',
      );
      await save(defaultRec);
      return defaultRec;
    }
    return SettingsRecord.fromRow(raw.first);
  }

  Future<void> save(SettingsRecord r) async {
    await (await db.database).insert(
      'settings',
      r.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

class SettingsNotifier extends AsyncNotifier<SettingsRecord> {
  @override
  Future<SettingsRecord> build() async {
    final repo = ref.watch(settingsRepoProvider);
    return repo.load();
  }

  Future<void> save(SettingsRecord r) async {
    if (r.displayName.trim().isEmpty) {
      throw ArgumentError('Display name is required');
    }
    final repo = ref.read(settingsRepoProvider);
    final previous = state.valueOrNull;
    await repo.save(r);
    state = AsyncData(r);
    if (previous?.cutoffHour != r.cutoffHour) await refreshDerivedData(ref);
  }
}
