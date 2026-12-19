import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/utils/daily_insights.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../core/widgets/section_card.dart';
import '../../../providers.dart';

/// Compact daily payoff card answering "What is safe to spend right now?"
/// alongside upcoming 7-day bills, weekly spending pace, and optional
/// evening check-in nudge.
class DailyPulseCard extends ConsumerWidget {
  const DailyPulseCard({super.key});

  bool _isPastReminder(String? hhmm, DateTime now) {
    if (hhmm == null) return false;
    final parts = hhmm.split(':');
    if (parts.length != 2) return false;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return false;
    return now.hour > h || (now.hour == h && now.minute >= m);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).valueOrNull ?? [];
    final all = ref.watch(activityProvider).valueOrNull;
    if (accounts.isEmpty || all == null) return const SizedBox.shrink();

    final goals = ref.watch(goalsProvider).valueOrNull ?? [];
    final recurring = ref.watch(recurringProvider).valueOrNull ?? [];
    final prefs = ref.watch(devicePrefsProvider).valueOrNull;
    final hideBalances = prefs?.hideBalances ?? false;
    final now = ref.watch(activityClockProvider).valueOrNull ?? DateTime.now();

    final insights = DailyInsights.compute(
      accounts: accounts,
      goals: goals,
      recurring: recurring,
      activity: all,
      now: now,
    );

    final money = Money.of(context);
    final colors = Theme.of(context).colorScheme;
    final safeText = hideBalances ? '••••••' : money.format(insights.safeToSpend);
    final todayEntries = all.on(now);
    final loggedToday =
        todayEntries.transactions.isNotEmpty ||
        todayEntries.contributions.isNotEmpty;
    final showCheckInNudge =
        !loggedToday && _isPastReminder(prefs?.dailyReminderTime, now);

    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: SectionCard(
        title: 'Safe to spend',
        subtitle: 'After active goals & 7-day bills · Tap for breakdown',
        titleIcon: Icons.shield_outlined,
        trailing: Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
        onTap: () => _showBreakdown(context, insights, hideBalances),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              safeText,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: insights.safeToSpend < 0
                    ? colors.error
                    : colors.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (insights.upcomingBillsCount > 0) ...[
              const SizedBox(height: AppSpace.sm),
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.control),
                onTap: () => context.go(Routes.recurring),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_repeat,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpace.xs),
                      Expanded(
                        child: Text(
                          'Upcoming bills (7d): ${insights.upcomingBillsCount} · ${hideBalances ? '••••••' : money.format(insights.upcomingBillsTotal)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (insights.weeklyDeltaPercent != null) ...[
              const SizedBox(height: AppSpace.xs),
              Text(
                insights.weeklyDeltaPercent! <= 0
                    ? '7-day spending is ${insights.weeklyDeltaPercent!.abs().round()}% lower than the week before.'
                    : '7-day spending is ${insights.weeklyDeltaPercent!.round()}% higher than the week before.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: insights.weeklyDeltaPercent! <= 0
                      ? colors.primary
                      : colors.error,
                ),
              ),
            ],
            if (showCheckInNudge) ...[
              const SizedBox(height: AppSpace.xs),
              Text(
                'Evening check-in · nothing logged today yet.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showBreakdown(
    BuildContext context,
    DailyInsights insights,
    bool hideBalances,
  ) {
    final money = Money.of(context);
    String fmt(double v) => hideBalances ? '••••••' : money.format(v);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Safe to spend breakdown',
                style: Theme.of(c).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpace.md),
              _BreakdownRow(
                label: 'Account balances',
                value: fmt(insights.totalBalance),
              ),
              _BreakdownRow(
                label: 'Active goal allocations',
                value: hideBalances
                    ? '••••••'
                    : '−${money.format(insights.allocatedToGoals)}',
              ),
              _BreakdownRow(
                label: 'Upcoming bills (7 days)',
                value: hideBalances
                    ? '••••••'
                    : '−${money.format(insights.upcomingBillsTotal)}',
              ),
              const Divider(height: 20),
              _BreakdownRow(
                label: 'Safe to spend',
                value: fmt(insights.safeToSpend),
                bold: true,
                valueColor: insights.safeToSpend < 0
                    ? Theme.of(c).colorScheme.error
                    : Theme.of(c).colorScheme.primary,
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'Goal savings stay inside your accounts; this shows what is left for everyday spending.',
                style: Theme.of(c).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _BreakdownRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: bold
                  ? Theme.of(context).textTheme.titleMedium
                  : Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Text(
            value,
            style:
                (bold
                        ? Theme.of(context).textTheme.titleMedium
                        : Theme.of(context).textTheme.bodyMedium)
                    ?.copyWith(
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                      color: valueColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
          ),
        ],
      ),
    );
  }
}
