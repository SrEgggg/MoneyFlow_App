import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';
import '../database/database.dart';
import '../models/models.dart';
class JournalRepo {
  final AppDatabase db;
  JournalRepo(this.db);

  Future<List<JournalRecord>> all() async {
    final rows = await (await db.database).query(
      'journal_entries',
      orderBy: 'entry_date DESC, id DESC',
    );
    return rows.map(JournalRecord.fromRow).toList();
  }

  Future<int> insert(JournalRecord j) async {
    final row = Map<String, Object?>.from(j.toRow())..remove('id');
    return (await db.database).insert('journal_entries', row);
  }

  Future<void> update(JournalRecord j) async {
    await (await db.database).update(
      'journal_entries',
      j.toRow(),
      where: 'id = ?',
      whereArgs: [j.id],
    );
  }

  Future<void> delete(int id) async {
    await (await db.database).delete(
      'journal_entries',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

class JournalNotifier extends AsyncNotifier<List<JournalRecord>> {
  @override
  Future<List<JournalRecord>> build() async {
    final repo = ref.watch(journalRepoProvider);
    return repo.all();
  }

  Future<void> refresh() async {
    final repo = ref.read(journalRepoProvider);
    state = AsyncData(await repo.all());
  }

  Future<void> add(JournalRecord j) async {
    final repo = ref.read(journalRepoProvider);
    await repo.insert(j);
    await refresh();
  }

  Future<void> remove(int id) async {
    final repo = ref.read(journalRepoProvider);
    await repo.delete(id);
    await refresh();
  }
}
