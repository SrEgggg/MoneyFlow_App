import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/constants/categories.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/models.dart';

/// Column labels shown above [CashbookRow] entries in Cashbook Table view.
class CashbookHeaderBar extends StatelessWidget {
  const CashbookHeaderBar({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text('Details', style: style)),
          Expanded(flex: 2, child: Text('Account', style: style)),
          Expanded(
            flex: 2,
            child: Text('Income', textAlign: TextAlign.right, style: style),
          ),
          Expanded(
            flex: 2,
            child: Text('Expense', textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

/// Compact 4-column cashbook ledger row inspired by classic cashbooks:
/// Details/category | Account | Income (green) | Expense (red).
class CashbookRow extends StatelessWidget {
  final TxRecord tx;
  final VoidCallback onTap;

  const CashbookRow({super.key, required this.tx, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final category = Categories.resolve(context, tx.category);
    final transfer = tx.type == TxType.transfer;
    final income = tx.type == TxType.income;
    final note = tx.notes?.trim() ?? '';
    final title = transfer
        ? (note.isNotEmpty ? note : 'Transfer')
        : (note.isNotEmpty ? note : category.name);
    final subtitle = transfer
        ? 'Transfer'
        : (note.isNotEmpty ? category.name : '—');
    final accountLabel = transfer && tx.destinationAccount != null
        ? '${tx.account} → ${tx.destinationAccount}'
        : tx.account;
    final formatted = Money.of(context).format(tx.amount);
    final mutedDash = Text(
      '—',
      textAlign: TextAlign.right,
      style: TextStyle(
        color: colors.onSurfaceVariant.withValues(alpha: 0.6),
        fontSize: 13,
      ),
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: Text(
                accountLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: income
                  ? Text(
                      formatted,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  : mutedDash,
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: transfer
                  ? Text(
                      '↔ $formatted',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: transferColor(context),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  : !income
                  ? Text(
                      formatted,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.error,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  : mutedDash,
            ),
          ],
        ),
      ),
    );
  }
}

/// Sticky 3-column summary footer pinned below the Income/Expense action row:
/// Income (green) | Expenses (red) | Total (bold).
class CashbookStickyFooter extends StatelessWidget {
  final int incomeCents;
  final int expensesCents;
  final bool hideBalances;

  const CashbookStickyFooter({
    super.key,
    required this.incomeCents,
    required this.expensesCents,
    this.hideBalances = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final money = Money.of(context);
    final totalCents = incomeCents - expensesCents;
    String fmt(int cents) => hideBalances ? '••••••' : money.format(cents / 100);

    return Container(
      margin: const EdgeInsets.only(top: AppSpace.xs),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _Col(
              label: 'Income',
              value: fmt(incomeCents),
              labelColor: colors.primary,
              valueColor: colors.primary,
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: colors.outline.withValues(alpha: 0.35),
            ),
            _Col(
              label: 'Expenses',
              value: fmt(expensesCents),
              labelColor: colors.error,
              valueColor: colors.error,
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: colors.outline.withValues(alpha: 0.35),
            ),
            _Col(
              label: 'Total',
              value: fmt(totalCents),
              labelColor: colors.onSurfaceVariant,
              valueColor: totalCents < 0 ? colors.error : colors.onSurface,
            ),
          ],
        ),
      ),
    );
  }
}

class _Col extends StatelessWidget {
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  const _Col({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: labelColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: valueColor,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
