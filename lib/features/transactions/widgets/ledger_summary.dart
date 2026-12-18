import 'package:flutter/material.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_ui.dart';

/// A presentation of already-filtered amounts in centavos, not account balances.
class LedgerSummary extends StatelessWidget {
  final int income;
  final int expenses;
  final int count;
  const LedgerSummary({
    super.key,
    required this.income,
    required this.expenses,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final net = income - expenses;
    return Container(
      margin: const EdgeInsets.all(AppSpace.md),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Filtered cash flow', style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpace.xs),
          Text(
            Money.of(context).format(net / 100),
            semanticsLabel:
                'Net cash flow ${Money.of(context).format(net / 100)}',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 28,
              color: net < 0 ? colors.error : colors.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = MediaQuery.textScalerOf(context).scale(14) > 20;
              return Wrap(
                spacing: AppSpace.md,
                runSpacing: AppSpace.sm,
                children: [
                  for (final item in [
                    ('Income', income, colors.primary),
                    ('Expenses', expenses, colors.error),
                  ])
                    SizedBox(
                      width: stacked
                          ? constraints.maxWidth
                          : (constraints.maxWidth - AppSpace.md) / 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.$1, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 4),
                          Text(
                            Money.of(context).format(item.$2 / 100),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: item.$3,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            '$count ${count == 1 ? 'entry' : 'entries'} · Transfers excluded from totals',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
