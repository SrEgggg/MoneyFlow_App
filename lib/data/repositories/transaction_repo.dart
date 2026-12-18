import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/utils/money_amount.dart';
import '../../providers.dart';
import '../database/database.dart';
import '../models/enums.dart';
import '../models/models.dart';
class TransactionRepo {
  final AppDatabase db;
  TransactionRepo(this.db);

  Future<List<TxRecord>> all({int? limit}) async {
    final rows = await (await db.database).query(
      'transactions',
      orderBy: 'occurred_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(TxRecord.fromRow).toList();
  }

  Future<TxRecord?> byId(int id) async {
    final rows = await (await db.database).query(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    return TxRecord.fromRow(rows.first);
  }

  Future<void> _adjustBalance(
    Transaction txn,
    TxRecord tx,
    double direction,
  ) async {
    MoneyAmount.require(tx.amount);
    if (tx.type == TxType.transfer) {
      final destination = tx.destinationAccount;
      if (destination == null || destination == tx.account) {
        throw ArgumentError('Choose two different accounts.');
      }
      final source = direction > 0 ? tx.account : destination;
      final target = direction > 0 ? destination : tx.account;
      final targets = await txn.query(
        'accounts',
        where: 'name = ?',
        whereArgs: [target],
      );
      if (targets.length != 1) {
        throw StateError('Choose two uniquely named accounts.');
      }
      MoneyAmount.require(
        MoneyAmount.round((targets.single['balance'] as num) + tx.amount),
        signed: true,
      );
      final rows = await txn.query(
        'accounts',
        where: 'name = ?',
        whereArgs: [source],
      );
      if (rows.length != 1 ||
          (rows.single['balance'] as num).toDouble() + 0.000001 < tx.amount) {
        throw StateError('Insufficient available balance.');
      }
      MoneyAmount.require(rows.single['balance'] as num, signed: true);
      final debited = await txn.rawUpdate(
        'UPDATE accounts SET balance = ROUND(balance - ?, 2) WHERE name = ?',
        [tx.amount, source],
      );
      final credited = await txn.rawUpdate(
        'UPDATE accounts SET balance = ROUND(balance + ?, 2) WHERE name = ?',
        [tx.amount, target],
      );
      if (debited != 1 || credited != 1) {
        throw StateError('Choose two existing accounts.');
      }
      return;
    }
    final delta = tx.amount * (tx.type == TxType.income ? 1 : -1) * direction;
    final accounts = await txn.query(
      'accounts',
      where: 'name = ?',
      whereArgs: [tx.account],
    );
    if (accounts.length != 1) {
      throw StateError('Rename duplicate accounts before recording money.');
    }
    MoneyAmount.require(
      MoneyAmount.round((accounts.single['balance'] as num) + delta),
      signed: true,
    );
    final changed = await txn.rawUpdate(
      'UPDATE accounts SET balance = ROUND(balance + ?, 2) WHERE name = ?',
      [delta, tx.account],
    );
    if (changed != 1) {
      throw StateError('Choose an existing, uniquely named account');
    }
  }

  Future<int> insert(TxRecord tx) async {
    return (await db.database).transaction(
      (txn) => insertInTransaction(txn, tx),
    );
  }

  /// Share the ordinary balance update with atomic multi-record operations.
  /// The caller owns the database transaction and its commit/rollback.
  Future<int> insertInTransaction(Transaction txn, TxRecord tx) async {
    await _adjustBalance(txn, tx, 1);
    final row = Map<String, Object?>.from(tx.toRow())..remove('id');
    return txn.insert('transactions', row);
  }

  Future<int> moveMoney(TxRecord tx) async {
    return (await db.database).transaction((txn) async {
      if (tx.type == TxType.expense) {
        final rows = await txn.query(
          'accounts',
          where: 'name = ?',
          whereArgs: [tx.account],
        );
        if (rows.length != 1 ||
            (rows.single['balance'] as num).toDouble() + 0.000001 < tx.amount) {
          throw StateError('Insufficient available balance.');
        }
      }
      return insertInTransaction(txn, tx);
    });
  }

  Future<void> update(TxRecord tx) async {
    await (await db.database).transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [tx.id],
      );
      if (rows.isEmpty) throw StateError('Transaction no longer exists');
      await _adjustBalance(txn, TxRecord.fromRow(rows.single), -1);
      await _adjustBalance(txn, tx, 1);
      await txn.insert('transaction_revisions', {
        'transaction_id': tx.id,
        'old_values': jsonEncode(rows.single),
        'new_values': jsonEncode(tx.toRow()),
        'changed_at': DateTime.now().toIso8601String(),
      });
      await txn.update(
        'transactions',
        tx.toRow(),
        where: 'id = ?',
        whereArgs: [tx.id],
      );
    });
  }

  Future<void> delete(int id) async {
    await (await db.database).transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [id],
      );
      if (rows.isEmpty) return;
      await _adjustBalance(txn, TxRecord.fromRow(rows.single), -1);
      await txn.delete('transactions', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Undo only the exact entry just saved; never erase a later edit.
  Future<void> undoAdded(TxRecord expected) async {
    await (await db.database).transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [expected.id],
      );
      if (rows.isEmpty ||
          jsonEncode(TxRecord.fromRow(rows.single).toRow()) !=
              jsonEncode(expected.toRow())) {
        throw StateError(
          'This entry changed or was already removed. Review it in History.',
        );
      }
      if (expected.type == TxType.income) {
        final accounts = await txn.query(
          'accounts',
          where: 'name = ?',
          whereArgs: [expected.account],
        );
        if (accounts.length != 1 ||
            (accounts.single['balance'] as num) + .000001 < expected.amount) {
          throw StateError(
            'This income has already been used. Review the account before undoing.',
          );
        }
      }
      await _adjustBalance(txn, expected, -1);
      await txn.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: [expected.id],
      );
    });
  }

  Future<List<TxRecord>> range(DateTime from, DateTime to) async {
    final rows = await (await db.database).query(
      'transactions',
      where: 'occurred_at >= ? AND occurred_at <= ?',
      whereArgs: [from.toIso8601String(), to.toIso8601String()],
      orderBy: 'occurred_at ASC',
    );
    return rows.map(TxRecord.fromRow).toList();
  }
}

class TransactionsNotifier extends AsyncNotifier<List<TxRecord>> {
  final _requests = Expando<Future<int>>();
  @override
  Future<List<TxRecord>> build() => ref.watch(transactionRepoProvider).all();
  Future<void> refresh() async {
    state = AsyncData(await ref.read(transactionRepoProvider).all());
  }

  Future<void> _afterWrite() async {
    // A derived-state failure must never report a committed write as unsaved.
    var refreshFailed = false;
    for (final refresh in <Future<void> Function()>[
      this.refresh,
      () => ref.read(accountsProvider.notifier).refresh(),
    ]) {
      try {
        await refresh();
      } catch (_) {
        refreshFailed = true;
      }
    }
    await refreshDerivedData(ref);
    if (refreshFailed) {
      ref.read(derivedDataIssueProvider.notifier).state =
          'Your changes were saved. Refresh the overview to reload totals.';
    }
  }

  Future<int> add(TxRecord tx) => _requests[tx] ??= _add(tx);
  Future<int> _add(TxRecord tx) async {
    int id;
    try {
      id = await ref.read(transactionRepoProvider).insert(tx);
    } catch (_) {
      _requests[tx] = null;
      rethrow;
    }
    await _afterWrite();
    return id;
  }

  Future<void> undoAdded(TxRecord expected) async {
    await ref.read(transactionRepoProvider).undoAdded(expected);
    await _afterWrite();
  }

  Future<void> moveMoney(TxRecord tx) async {
    await ref.read(transactionRepoProvider).moveMoney(tx);
    await _afterWrite();
  }

  Future<void> edit(TxRecord old, TxRecord updated) async {
    await ref.read(transactionRepoProvider).update(updated);
    await _afterWrite();
  }

  Future<void> remove(int id) async {
    await ref.read(transactionRepoProvider).delete(id);
    await _afterWrite();
  }
}

/// Rebuild recoverable analytics without changing the outcome of a saved edit.
Future<void> refreshDerivedData(Ref ref) async {
  try {
    await ref
        .read(recalcServiceProvider)
        .recomputeAll(
          cutoffHour: (await ref.read(settingsRepoProvider).load()).cutoffHour,
        );
    ref.read(derivedDataIssueProvider.notifier).state = null;
  } catch (error, stack) {
    ref
        .read(appLoggerProvider)
        .error(
          'Saved data retained; analytics refresh failed.',
          error: error,
          stack: stack,
        );
    ref.read(derivedDataIssueProvider.notifier).state =
        'Your data is saved. Analytics need a refresh. Pull down on Home to retry.';
  }
  ref.invalidate(dailyCacheForMonthProvider);
  ref.invalidate(dailyCacheForDayProvider);
  ref.invalidate(earnedAchievementsProvider);
}
