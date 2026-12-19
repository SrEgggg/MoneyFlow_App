import '../../data/models/budget.dart';
import '../../data/models/enums.dart';
import '../../data/models/models.dart';
import 'activity_summary.dart';
import 'money_amount.dart';

/// Daily snapshot computed from existing local records to power the Home
/// "Safe to spend" pulse card.
class DailyInsights {
  final double totalBalance;
  final double allocatedToGoals;
  final int upcomingBillsCount;
  final double upcomingBillsTotal;
  final double safeToSpend;
  final double weeklyExpenses;
  final double previousWeeklyExpenses;
  final double? weeklyDeltaPercent;

  const DailyInsights({
    required this.totalBalance,
    required this.allocatedToGoals,
    required this.upcomingBillsCount,
    required this.upcomingBillsTotal,
    required this.safeToSpend,
    required this.weeklyExpenses,
    required this.previousWeeklyExpenses,
    required this.weeklyDeltaPercent,
  });

  factory DailyInsights.compute({
    required List<AccountRecord> accounts,
    required List<GoalRecord> goals,
    required List<RecurringTransactionRecord> recurring,
    required ActivitySummary activity,
    required DateTime now,
  }) {
    final totalBalance = MoneyAmount.round(
      accounts.fold<double>(0, (sum, a) => sum + a.balance),
    );
    final allocatedToGoals = MoneyAmount.round(
      goals
          .where((g) => g.status == GoalStatus.active)
          .fold<double>(0, (sum, g) => sum + g.currentAmount),
    );

    final todayStart = ActivitySummary.day(now);
    final weekEnd = DateTime(todayStart.year, todayStart.month, todayStart.day + 7);

    var upcomingCount = 0;
    var upcomingTotal = 0.0;
    for (final rule in recurring) {
      if (!rule.isActive || rule.type != TxType.expense) continue;
      final runDay = ActivitySummary.day(rule.nextRunAt);
      if (!runDay.isBefore(todayStart) && runDay.isBefore(weekEnd)) {
        upcomingCount++;
        upcomingTotal += rule.amount;
      }
    }
    upcomingTotal = MoneyAmount.round(upcomingTotal);

    final safeToSpend = MoneyAmount.round(
      totalBalance - allocatedToGoals - upcomingTotal,
    );

    final currentWeekStart = DateTime(
      todayStart.year,
      todayStart.month,
      todayStart.day - 6,
    );
    final tomorrowStart = DateTime(
      todayStart.year,
      todayStart.month,
      todayStart.day + 1,
    );
    final previousWeekStart = DateTime(
      todayStart.year,
      todayStart.month,
      todayStart.day - 13,
    );

    final weeklyExpenses = MoneyAmount.round(
      activity.between(currentWeekStart, tomorrowStart).expenses,
    );
    final previousWeeklyExpenses = MoneyAmount.round(
      activity.between(previousWeekStart, currentWeekStart).expenses,
    );
    final weeklyDeltaPercent = previousWeeklyExpenses > 0 && weeklyExpenses > 0
        ? ((weeklyExpenses - previousWeeklyExpenses) / previousWeeklyExpenses) *
              100
        : null;

    return DailyInsights(
      totalBalance: totalBalance,
      allocatedToGoals: allocatedToGoals,
      upcomingBillsCount: upcomingCount,
      upcomingBillsTotal: upcomingTotal,
      safeToSpend: safeToSpend,
      weeklyExpenses: weeklyExpenses,
      previousWeeklyExpenses: previousWeeklyExpenses,
      weeklyDeltaPercent: weeklyDeltaPercent,
    );
  }
}
