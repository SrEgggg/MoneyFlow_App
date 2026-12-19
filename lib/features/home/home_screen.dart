import 'widgets/today_check_in.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/constants/categories.dart';
import '../../core/utils/daily_insights.dart';
import '../../core/utils/financial_day.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_ui.dart';
import '../../core/widgets/section_card.dart';
import '../../data/models/enums.dart';
import '../../providers.dart';
import '../accounts/money_movement_dialog.dart';
import '../transactions/widgets/quick_add_form.dart';
import 'widgets/active_goals_list.dart';
import 'widgets/daily_pulse_card.dart';
import 'widgets/onboarding_card.dart';
import 'widgets/recent_transactions_card.dart';
import 'widgets/total_savings_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(activityClockProvider).valueOrNull ?? DateTime.now();
    final name =
        ref.watch(settingsProvider).valueOrNull?.displayName.trim() ?? 'there';
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    final issue =
        ref.watch(derivedDataIssueProvider) ??
        ref.watch(recurringIssueProvider);
    final postedNotice = ref.watch(recurringPostedNoticeProvider);
    final prefs = ref.watch(devicePrefsProvider).valueOrNull;
    final hideBalances = prefs?.hideBalances ?? false;
    final accounts = ref.watch(accountsProvider).valueOrNull ?? [];
    final goals = ref.watch(goalsProvider).valueOrNull ?? [];
    final recurring = ref.watch(recurringProvider).valueOrNull ?? [];
    final budgets = ref.watch(budgetsProvider).valueOrNull ?? [];
    final txs = ref.watch(transactionsProvider).valueOrNull ?? [];
    final activity = ref.watch(activityProvider).valueOrNull;
    final cutoff = ref.watch(settingsProvider).valueOrNull?.cutoffHour ?? 3;

    final monthKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    final activeBudgets = budgets
        .where((b) => b.monthKey == null || b.monthKey == monthKey)
        .toList();
    final monthStart = FinancialDay.startOfMonth(now, cutoffHour: cutoff);
    final monthEnd = FinancialDay.endOfMonth(now, cutoffHour: cutoff);
    final spentByCat = <String, double>{};
    for (final t in txs) {
      if (t.type != TxType.expense) continue;
      if (t.occurredAt.isBefore(monthStart) || t.occurredAt.isAfter(monthEnd)) {
        continue;
      }
      spentByCat[t.category] = (spentByCat[t.category] ?? 0) + t.amount;
    }
    final budgetAlerts = <({String label, String detail, bool exceeded})>[];
    for (final b in activeBudgets) {
      if (b.amount <= 0) continue;
      final spent = spentByCat[b.category] ?? 0;
      final ratio = spent / b.amount;
      if (ratio >= 0.8) {
        final pct = (ratio * 100).round();
        budgetAlerts.add((
          label: Categories.resolve(context, b.category).name,
          detail: ratio >= 1.0
              ? 'Budget exceeded ($pct%)'
              : 'At $pct% of monthly budget',
          exceeded: ratio >= 1.0,
        ));
      }
    }
    final insights = activity == null
        ? null
        : DailyInsights.compute(
            accounts: accounts,
            goals: goals,
            recurring: recurring,
            activity: activity,
            now: now,
          );
    final upcomingCount = insights?.upcomingBillsCount ?? 0;
    final upcomingTotal = insights?.upcomingBillsTotal ?? 0;
    final hasAnyAlert =
        issue != null || budgetAlerts.isNotEmpty || upcomingCount > 0;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(accountsProvider);
            ref.invalidate(transactionsProvider);
            ref.invalidate(goalsProvider);
            await ref.read(refreshDerivedDataProvider)();
            await Future.wait([
              ref.read(accountsProvider.future),
              ref.read(transactionsProvider.future),
              ref.read(goalsProvider.future),
            ]);
          },
          child: ListView(
            padding: AppSpace.page,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          name.isEmpty || name == 'there'
                              ? 'Your overview'
                              : name,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Notifications',
                    icon: Badge(
                      isLabelVisible: hasAnyAlert,
                      child: Icon(
                        hasAnyAlert
                            ? Icons.notification_important_outlined
                            : Icons.notifications_none,
                      ),
                    ),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      builder: (c) => SafeArea(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppSpace.lg),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Notifications',
                                style: Theme.of(c).textTheme.titleLarge,
                              ),
                              const SizedBox(height: AppSpace.md),
                              if (!hasAnyAlert)
                                const Text(
                                  'You’re all caught up. No alerts need your attention.',
                                ),
                              if (issue != null) ...[
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.warning_amber_rounded,
                                    color: Theme.of(c).colorScheme.error,
                                  ),
                                  title: Text(issue),
                                  onTap: ref.watch(recurringIssueProvider) ==
                                          null
                                      ? null
                                      : () {
                                          Navigator.pop(c);
                                          context.go(Routes.recurring);
                                        },
                                ),
                              ],
                              for (final alert in budgetAlerts)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.pie_chart_outline,
                                    color: alert.exceeded
                                        ? Theme.of(c).colorScheme.error
                                        : Theme.of(c).colorScheme.primary,
                                  ),
                                  title: Text(alert.label),
                                  subtitle: Text(alert.detail),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () {
                                    Navigator.pop(c);
                                    context.go(Routes.budgets);
                                  },
                                ),
                              if (upcomingCount > 0)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.event_repeat,
                                    color: Theme.of(c).colorScheme.primary,
                                  ),
                                  title: Text(
                                    '$upcomingCount upcoming ${upcomingCount == 1 ? 'bill' : 'bills'} in the next 7 days',
                                  ),
                                  subtitle: Text(
                                    hideBalances
                                        ? '••••••'
                                        : Money.of(c).format(upcomingTotal),
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () {
                                    Navigator.pop(c);
                                    context.go(Routes.recurring);
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              if (postedNotice != null) ...[
                SectionCard(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        postedNotice,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Wrap(
                        spacing: AppSpace.xs,
                        children: [
                          TextButton(
                            onPressed: () => context.go(Routes.transactions),
                            child: const Text('View history'),
                          ),
                          TextButton(
                            onPressed: () => ref
                                .read(recurringPostedNoticeProvider.notifier)
                                .state = null,
                            child: const Text('Dismiss'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
              ],
              const TotalSavingsCard(),
              const OnboardingCard(),
              const SizedBox(height: AppSpace.md),
              _QuickActions(),
              const TodayCheckIn(),
              const DailyPulseCard(),
              if (accounts.isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                _PlanningShortcuts(
                  budgetCount: activeBudgets.length,
                  recurringCount: recurring.where((r) => r.isActive).length,
                ),
              ],
              const SizedBox(height: AppSpace.lg),
              const RecentTransactionsCard(),
              const SizedBox(height: AppSpace.lg),
              const ActiveGoalsList(),
              const SizedBox(height: AppSpace.lg),
              ref
                  .watch(activityProvider)
                  .when(
                    loading: () => const LoadingPlaceholder(),
                    error: (_, __) => InlineNotice(
                      message: 'Could not load your monthly summary.',
                      actionLabel: 'Retry',
                      onAction: () => ref.invalidate(activityProvider),
                    ),
                    data: (all) {
                      final month = all.between(
                        DateTime(now.year, now.month),
                        DateTime(now.year, now.month, now.day + 1),
                      );
                      if (month.activeDays.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionCard(
                            title: 'This month',
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final columns =
                                    MediaQuery.textScalerOf(context).scale(14) >
                                        22
                                    ? 1
                                    : 2;
                                final width =
                                    (constraints.maxWidth -
                                        AppSpace.md * (columns - 1)) /
                                    columns;
                                return Wrap(
                                  spacing: AppSpace.md,
                                  runSpacing: AppSpace.md,
                                  children: [
                                    for (final metric in [
                                      ('Income', month.income),
                                      ('Expenses', month.expenses),
                                      ('Goal savings', month.saved),
                                      ('Net cash flow', month.net),
                                    ])
                                      SizedBox(
                                        width: width,
                                        child: StatTile(
                                          label: metric.$1,
                                          value: hideBalances
                                              ? '••••••'
                                              : Money.of(
                                                  context,
                                                ).format(metric.$2),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
              const SizedBox(height: AppSpace.md),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanningShortcuts extends StatelessWidget {
  final int budgetCount;
  final int recurringCount;
  const _PlanningShortcuts({
    required this.budgetCount,
    required this.recurringCount,
  });

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    final cards = [
      _ShortcutCard(
        icon: Icons.pie_chart_outline,
        title: 'Budgets',
        subtitle: budgetCount == 0 ? 'Set limits' : '$budgetCount active',
        onTap: () => context.go(Routes.budgets),
      ),
      _ShortcutCard(
        icon: Icons.event_repeat,
        title: 'Recurring',
        subtitle: recurringCount == 0
            ? 'Bills & salary'
            : '$recurringCount active',
        onTap: () => context.go(Routes.recurring),
      ),
    ];
    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          cards[0],
          const SizedBox(height: AppSpace.sm),
          cards[1],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: cards[0]),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: cards[1]),
        ],
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ShortcutCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SectionCard(
      padding: const EdgeInsets.all(AppSpace.sm),
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.primary),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 18, color: colors.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _QuickActions extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allAccounts = ref.watch(accountsProvider).valueOrNull ?? [];
    if (allAccounts.isEmpty) return const SizedBox.shrink();
    final archived =
        ref.watch(devicePrefsProvider).valueOrNull?.archivedAccounts ??
        const <String>{};
    final active = allAccounts
        .where((a) => !archived.contains(a.name))
        .toList();
    final accounts = active.isNotEmpty ? active : allAccounts;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 22;
    final buttons = <Widget>[
      for (final action in [
        (TxType.income, 'Add income', Icons.add_circle_outline),
        (TxType.expense, 'Add expense', Icons.remove_circle_outline),
        (TxType.transfer, 'Transfer', Icons.swap_horiz),
      ])
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpace.md,
              horizontal: AppSpace.sm,
            ),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            side: BorderSide(
              color: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: .35),
            ),
          ),
          onPressed: accounts.isEmpty
              ? null
              : () {
                  if (action.$1 == TxType.transfer) {
                    showDialog<void>(
                      context: context,
                      builder: (_) => MoneyMovementDialog(accounts: accounts),
                    );
                  } else {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      showDragHandle: true,
                      builder: (c) => SizedBox(
                        height: MediaQuery.sizeOf(c).height * .85,
                        child: Padding(
                          padding: EdgeInsets.only(
                            bottom: MediaQuery.viewInsetsOf(c).bottom,
                          ),
                          child: QuickAddForm(
                            accounts: accounts,
                            initialType: action.$1,
                            onSaved: () => Navigator.pop(c),
                          ),
                        ),
                      ),
                    );
                  }
                },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                action.$3,
                size: 26,
                color: action.$1 == TxType.income
                    ? Theme.of(context).colorScheme.primary
                    : action.$1 == TxType.expense
                    ? Theme.of(context).colorScheme.error
                    : transferColor(context),
              ),
              const SizedBox(height: 8),
              Text(
                action.$2,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
    ];
    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final button in buttons)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: button),
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: buttons[i]),
          ],
        ],
      ),
    );
  }
}
