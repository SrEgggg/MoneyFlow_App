import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/money_amount.dart';
import '../../providers.dart';
import '../database/database.dart';
import '../models/models.dart';
class AccountRepo {
  final AppDatabase db;
  AccountRepo(this.db);

  Future<List<AccountRecord>> all() async {
    final rows = await (await db.database).query(
      'accounts',
      orderBy: 'sort_order, id',
    );
    return rows.map(AccountRecord.fromRow).toList();
  }

  Future<List<AccountRecord>> byType(String type) async {
    final rows = await (await db.database).query(
      'accounts',
      where: 'type = ?',
      whereArgs: [type],
      orderBy: 'sort_order, id',
    );
    return rows.map(AccountRecord.fromRow).toList();
  }

  Future<double> totalBalance() async {
    final rows = await (await db.database).rawQuery(
      'SELECT COALESCE(SUM(balance), 0) AS total FROM accounts',
    );
    final v = rows.first['total'];
    if (v == null) return 0;
    return (v as num).toDouble();
  }

  Future<int> insert(AccountRecord r) async {
    MoneyAmount.require(r.balance, signed: true);
    if (r.name.trim().isEmpty) throw ArgumentError('Account name is required');
    final row = Map<String, Object?>.from(r.toRow())..remove('id');
    row['name'] = r.name.trim();
    return (await db.database).transaction((txn) async {
      final accounts = await txn.query('accounts', columns: ['name']);
      if (accounts.any(
        (a) =>
            (a['name'] as String).trim().toLowerCase() ==
            r.name.trim().toLowerCase(),
      )) {
        throw StateError('Account names must be unique');
      }
      return txn.insert('accounts', row);
    });
  }

  Future<bool> hasLinkedRecords(String name) async {
    final database = await db.database;
    final tx = await database.query(
      'transactions',
      columns: ['id'],
      where: 'account = ? OR destination_account = ?',
      whereArgs: [name, name],
      limit: 1,
    );
    final rules = await database.query(
      'recurring_transactions',
      columns: ['id'],
      where: 'account = ?',
      whereArgs: [name],
      limit: 1,
    );
    return tx.isNotEmpty || rules.isNotEmpty;
  }

  Future<void> update(AccountRecord r, {double? expectedBalance}) async {
    MoneyAmount.require(r.balance, signed: true);
    if (r.name.trim().isEmpty || !r.balance.isFinite) {
      throw ArgumentError('Enter a valid account name and balance');
    }
    await (await db.database).transaction((txn) async {
      final old = await txn.query(
        'accounts',
        where: 'id = ?',
        whereArgs: [r.id],
      );
      if (old.isEmpty) throw StateError('Account no longer exists');
      final liveBalance = (old.single['balance'] as num).toDouble();
      if (expectedBalance != null &&
          r.balance != expectedBalance &&
          liveBalance != expectedBalance) {
        throw StateError(
          'The balance changed while editing. Reopen the account before correcting it.',
        );
      }
      final others = await txn.query(
        'accounts',
        where: 'id != ?',
        whereArgs: [r.id],
      );
      if (others.any(
        (a) =>
            (a['name'] as String).trim().toLowerCase() ==
            r.name.trim().toLowerCase(),
      )) {
        throw StateError('Account names must be unique');
      }
      final sameOldName = await txn.query(
        'accounts',
        where: 'name = ?',
        whereArgs: [old.single['name']],
      );
      // Legacy duplicates cannot be attributed retrospectively. Keep historical
      // references on the original name until the remaining account is renamed.
      if (sameOldName.length == 1) {
        await txn.update(
          'transactions',
          {'account': r.name.trim()},
          where: 'account = ?',
          whereArgs: [old.single['name']],
        );
        await txn.update(
          'transactions',
          {'destination_account': r.name.trim()},
          where: 'destination_account = ?',
          whereArgs: [old.single['name']],
        );
        await txn.update(
          'recurring_transactions',
          {'account': r.name.trim()},
          where: 'account = ?',
          whereArgs: [old.single['name']],
        );
      }
      await txn.update(
        'accounts',
        r.toRow()
          ..['name'] = r.name.trim()
          ..['balance'] =
              expectedBalance != null && r.balance == expectedBalance
              ? liveBalance
              : r.balance,
        where: 'id = ?',
        whereArgs: [r.id],
      );
    });
  }

  Future<void> delete(int id) async {
    await (await db.database).transaction((txn) async {
      final old = await txn.query('accounts', where: 'id = ?', whereArgs: [id]);
      if (old.isEmpty) return;
      for (final table in ['transactions', 'recurring_transactions']) {
        final linked = await txn.query(
          table,
          where: table == 'transactions'
              ? 'account = ? OR destination_account = ?'
              : 'account = ?',
          whereArgs: table == 'transactions'
              ? [old.single['name'], old.single['name']]
              : [old.single['name']],
          limit: 1,
        );
        if (linked.isNotEmpty) {
          throw StateError(
            'This account has linked transactions or recurring rules and cannot be deleted. Your history has been kept.',
          );
        }
      }
      await txn.delete('accounts', where: 'id = ?', whereArgs: [id]);
    });
  }
}

class AccountsNotifier extends AsyncNotifier<List<AccountRecord>> {
  @override
  Future<List<AccountRecord>> build() async {
    final repo = ref.watch(accountRepoProvider);
    return repo.all();
  }

  Future<void> refresh() async {
    final repo = ref.read(accountRepoProvider);
    state = AsyncData(await repo.all());
  }

  Future<void> add(AccountRecord a) async {
    final repo = ref.read(accountRepoProvider);
    await repo.insert(a);
    await refresh();
  }

  Future<void> edit(AccountRecord a, {double? expectedBalance}) async {
    final repo = ref.read(accountRepoProvider);
    await repo.update(a, expectedBalance: expectedBalance);
    ref.invalidate(transactionsProvider);
    ref.invalidate(recurringProvider);
    await refresh();
  }

  Future<void> remove(int id) async {
    final repo = ref.read(accountRepoProvider);
    await repo.delete(id);
    await refresh();
  }
}
