import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/goal_photo_data.dart';
import '../../core/utils/money_amount.dart';
import '../../providers.dart';
import '../database/database.dart';
import '../models/enums.dart';
import '../models/models.dart';
class GoalRepo {
  final AppDatabase db;
  GoalRepo(this.db);

  Future<List<GoalRecord>> all() async {
    final rows = await (await db.database).query(
      'goals',
      orderBy: 'sort_order, id',
    );
    return rows.map(GoalRecord.fromRow).toList();
  }

  Future<List<GoalRecord>> byStatus(GoalStatus status) async {
    final rows = await (await db.database).query(
      'goals',
      where: 'status = ?',
      whereArgs: [status.id],
      orderBy: 'sort_order, id',
    );
    return rows.map(GoalRecord.fromRow).toList();
  }

  void _validateGoal(GoalRecord g) {
    MoneyAmount.require(g.targetAmount);
    MoneyAmount.require(g.currentAmount, zero: true);
    if (g.monthlyTarget != null) MoneyAmount.require(g.monthlyTarget!);
    GoalPhotoData.decode(g.photo);
    if (g.name.trim().isEmpty ||
        !g.targetAmount.isFinite ||
        g.targetAmount <= 0 ||
        g.targetAmount > 999999999.99 ||
        !g.currentAmount.isFinite ||
        g.currentAmount < 0) {
      throw ArgumentError('Enter a goal name and a valid positive target.');
    }
    if (g.monthlyTarget != null &&
        (!g.monthlyTarget!.isFinite ||
            g.monthlyTarget! <= 0 ||
            g.monthlyTarget! > 999999999.99)) {
      throw ArgumentError('Monthly target must be a valid positive amount.');
    }
  }

  Future<int> insert(GoalRecord g) async {
    _validateGoal(g);
    final row = Map<String, Object?>.from(g.toRow())..remove('id');
    return (await db.database).insert('goals', row);
  }

  Future<void> update(GoalRecord g) async {
    _validateGoal(g);
    await (await db.database).transaction((txn) async {
      final existing = await txn.query(
        'goals',
        where: 'id = ?',
        whereArgs: [g.id],
      );
      if (existing.isEmpty) throw StateError('Goal no longer exists.');
      final saved = MoneyAmount.round(existing.single['current_amount'] as num);
      final row = g.toRow();
      row['current_amount'] = saved;
      row['status'] = saved >= g.targetAmount ? 'completed' : 'active';
      row['completed_at'] = saved >= g.targetAmount
          ? existing.single['completed_at'] ?? DateTime.now().toIso8601String()
          : null;
      await txn.update('goals', row, where: 'id = ?', whereArgs: [g.id]);
    });
  }

  Future<void> delete(int id) async {
    await (await db.database).transaction((txn) async {
      await txn.delete(
        'goal_contributions',
        where: 'goal_id = ?',
        whereArgs: [id],
      );
      await txn.delete('goals', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<GoalContribution>> contributionsFor(int goalId) async {
    final rows = await (await db.database).query(
      'goal_contributions',
      where: 'goal_id = ?',
      whereArgs: [goalId],
      orderBy: 'contributed_at DESC',
    );
    return rows.map(GoalContribution.fromRow).toList();
  }

  Future<List<GoalContribution>> allContributions() async {
    final rows = await (await db.database).query(
      'goal_contributions',
      orderBy: 'contributed_at DESC',
    );
    return rows.map(GoalContribution.fromRow).toList();
  }

  Future<void> withdraw(int goalId, double amount) async {
    MoneyAmount.require(amount);
    await (await db.database).transaction((txn) async {
      final rows = await txn.query(
        'goals',
        where: 'id = ?',
        whereArgs: [goalId],
      );
      if (rows.isEmpty) throw StateError('Goal no longer exists.');
      final g = GoalRecord.fromRow(rows.single);
      if (MoneyAmount.cents(amount) > MoneyAmount.cents(g.currentAmount)) {
        throw StateError('Amount exceeds saved money.');
      }
      await txn.insert(
        'goal_contributions',
        GoalContribution(
          goalId: goalId,
          amount: -amount,
          contributedAt: DateTime.now(),
          notes: 'Withdrawal from goal allocation',
        ).toRow(),
      );
      await txn.update(
        'goals',
        {
          'current_amount':
              (MoneyAmount.cents(g.currentAmount) - MoneyAmount.cents(amount)) /
              100,
          'status':
              MoneyAmount.cents(g.currentAmount) - MoneyAmount.cents(amount) >=
                  MoneyAmount.cents(g.targetAmount)
              ? 'completed'
              : 'active',
          'completed_at':
              MoneyAmount.cents(g.currentAmount) - MoneyAmount.cents(amount) >=
                  MoneyAmount.cents(g.targetAmount)
              ? g.completedAt?.toIso8601String()
              : null,
        },
        where: 'id = ?',
        whereArgs: [goalId],
      );
    });
  }

  Future<int> addContribution(GoalContribution c) async {
    MoneyAmount.require(c.amount);
    return (await db.database).transaction((txn) async {
      final rows = await txn.query(
        'goals',
        where: 'id = ?',
        whereArgs: [c.goalId],
      );
      if (rows.isEmpty) throw StateError('Goal no longer exists.');
      final goal = GoalRecord.fromRow(rows.single);
      final current =
          (MoneyAmount.cents(goal.currentAmount) +
              MoneyAmount.cents(c.amount)) /
          100;
      if (current > goal.targetAmount + 0.000001) {
        throw StateError('Amount exceeds the remaining goal target.');
      }
      final id = await txn.insert(
        'goal_contributions',
        Map<String, Object?>.from(c.toRow())..remove('id'),
      );
      await txn.update(
        'goals',
        {
          'current_amount': current,
          'status': current >= goal.targetAmount
              ? GoalStatus.completed.id
              : goal.status.id,
          'completed_at': current >= goal.targetAmount
              ? c.contributedAt.toIso8601String()
              : goal.completedAt?.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [c.goalId],
      );
      return id;
    });
  }
}

class GoalsNotifier extends AsyncNotifier<List<GoalRecord>> {
  @override
  Future<List<GoalRecord>> build() async {
    final repo = ref.watch(goalRepoProvider);
    return repo.all();
  }

  Future<void> refresh() async {
    final repo = ref.read(goalRepoProvider);
    state = AsyncData(await repo.all());
  }

  Future<void> add(GoalRecord g) async {
    final repo = ref.read(goalRepoProvider);
    await repo.insert(g);
    await refresh();
  }

  Future<void> edit(GoalRecord g) async {
    final repo = ref.read(goalRepoProvider);
    await repo.update(g);
    await refresh();
  }

  Future<void> remove(int id) async {
    final repo = ref.read(goalRepoProvider);
    await repo.delete(id);
    await refresh();
  }

  Future<void> contribute(GoalRecord g, double amount, {String? notes}) async {
    final repo = ref.read(goalRepoProvider);
    if (g.id == null) return;
    await repo.addContribution(
      GoalContribution(
        goalId: g.id!,
        amount: amount,
        contributedAt: DateTime.now(),
        notes: notes,
      ),
    );
    await refresh();
  }
}
