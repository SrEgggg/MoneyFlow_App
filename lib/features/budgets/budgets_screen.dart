import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/financial_day.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_ui.dart';
import '../../data/models/budget.dart';
import '../../data/models/enums.dart';
import '../../providers.dart';
import 'widgets/budget_card.dart';
import 'widgets/budget_form.dart';

/// Per-category spending caps. Lists the budgets that apply to the current
/// month (plus any rolling ones with `monthKey == null`), each rendered with
/// a progress bar against the user's spend in that category so far.
class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  @override
  Widget build(BuildContext context) {
    final budgetsAsync = ref.watch(budgetsProvider);
    final cutoffHour = ref.watch(settingsProvider).valueOrNull?.cutoffHour ?? 3;
    final txs = ref.watch(transactionsProvider).valueOrNull ?? const [];
    final now = ref.watch(activityClockProvider).valueOrNull ?? DateTime.now();
    final monthKey =
        '${now.year.toString().padLeft(4, '0')}'
        '-${now.month.toString().padLeft(2, '0')}';
    final monthStart = FinancialDay.startOfMonth(now, cutoffHour: cutoffHour);
    final monthEnd = FinancialDay.endOfMonth(now, cutoffHour: cutoffHour);
    final spentByCat = <String, double>{};
    for (final t in txs) {
      if (t.type != TxType.expense) continue;
      if (t.occurredAt.isBefore(monthStart) || t.occurredAt.isAfter(monthEnd)) {
        continue;
      }
      spentByCat[t.category] = (spentByCat[t.category] ?? 0) + t.amount;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budgets'),
        actions: [
          IconButton(
            tooltip: 'Add budget',
            onPressed: () => _editBudget(context, ref, null),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: budgetsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ErrorView(
          message: 'Could not load budgets. Your saved data is unchanged.',
          onRetry: () => ref.invalidate(budgetsProvider),
        ),
        data: (allBudgets) {
          final budgets = allBudgets
              .where((b) => b.monthKey == null || b.monthKey == monthKey)
              .toList();
          return _BudgetBody(
            budgets: budgets,
            spent: spentByCat,
            onEdit: (b) => _editBudget(context, ref, b),
          );
        },
      ),
    );
  }

  Future<void> _editBudget(
    BuildContext context,
    WidgetRef ref,
    BudgetRecord? existing,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (_) => BudgetForm(existing: existing),
    );
    if (saved != true) return;
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        content: Text(
          existing == null ? 'Budget added' : 'Budget updated',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

class _BudgetBody extends StatelessWidget {
  final List<BudgetRecord> budgets;
  final Map<String, double> spent;
  final void Function(BudgetRecord) onEdit;

  const _BudgetBody({
    required this.budgets,
    required this.spent,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    if (budgets.isEmpty) return const _EmptyState();

    // Sort: exceeded first (by overrun), then by spent descending.
    final ordered = [...budgets]
      ..sort((a, b) {
        final aSpent = spent[a.category] ?? 0;
        final bSpent = spent[b.category] ?? 0;
        final aOver = aSpent - a.amount;
        final bOver = bSpent - b.amount;
        if (aOver > 0 && bOver <= 0) return -1;
        if (bOver > 0 && aOver <= 0) return 1;
        if (aOver > 0 && bOver > 0) return bOver.compareTo(aOver);
        return bSpent.compareTo(aSpent);
      });
    final totalCap = budgets.fold<double>(0, (s, b) => s + b.amount);
    final totalSpent = budgets.fold<double>(
      0,
      (s, b) => s + (spent[b.category] ?? 0),
    );

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          sliver: SliverToBoxAdapter(
            child: _BudgetSummary(cap: totalCap, spent: totalSpent),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          sliver: SliverList.separated(
            itemCount: ordered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final b = ordered[i];
              final s = spent[b.category] ?? 0;
              return BudgetCard(
                budget: b,
                spent: s,
                onTap: () => onEdit(b),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BudgetSummary extends StatelessWidget {
  final double cap;
  final double spent;
  const _BudgetSummary({required this.cap, required this.spent});

  @override
  Widget build(BuildContext context) {
    final remaining = cap - spent;
    final pct = cap > 0 ? (spent / cap).clamp(0.0, 1.5) : 0.0;
    final over = remaining < 0;
    final progressColor = over
        ? Theme.of(context).colorScheme.error
        : pct > 0.85
        ? const Color(0xFFEAB308)
        : Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: progressColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  over ? Icons.warning_amber_rounded : Icons.savings_outlined,
                  size: 18,
                  color: progressColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Total this month',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                over
                    ? 'Over ${Money.of(context).format((spent - cap).abs())}'
                    : '${Money.of(context).format(remaining)} left',
                style: TextStyle(
                  color: over
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _MiniStat(
                label: 'Spent',
                value: Money.of(context).format(spent),
                color: Theme.of(context).colorScheme.onSurface,
              ),
              const SizedBox(width: 18),
              _MiniStat(
                label: 'Cap',
                value: Money.of(context).format(cap),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  Container(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                  ),
                  FractionallySizedBox(
                    widthFactor: pct.clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: progressColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.pie_chart_outline_rounded,
                color: Theme.of(context).colorScheme.primary,
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No budgets yet',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Set monthly caps per category to keep spending in check.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
