import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/constants/categories.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/models.dart';

class TxListTile extends StatelessWidget {
  final bool ledger;
  final TxRecord tx;
  final VoidCallback onTap;
  const TxListTile({
    super.key,
    required this.tx,
    required this.onTap,
    this.ledger = false,
  });
  @override
  Widget build(BuildContext context) {
    final category = Categories.resolve(context, tx.category);
    final transfer = tx.type == TxType.transfer;
    final income = tx.type == TxType.income;
    final color = transfer
        ? transferColor(context)
        : income
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.error;
    final amount =
        '${transfer
            ? '↔ '
            : income
            ? '+'
            : '-'}${Money.of(context).format(tx.amount)}';
    final note = tx.notes?.trim() ?? '';
    final title = transfer
        ? 'Transfer'
        : ledger && note.isNotEmpty
        ? note
        : category.name;
    final description = transfer
        ? '${tx.account} → ${tx.destinationAccount}'
        : ledger
        ? note.isNotEmpty
              ? '${tx.account} · ${category.name}'
              : tx.account
        : '${tx.account} · ${D.dayMonth(tx.occurredAt)}';
    return Semantics(
      button: true,
      label:
          '${tx.type.label}, $title, ${Money.of(context).format(tx.amount)}, $description',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked =
                    constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20;
                final amountText = Text(
                  amount,
                  textAlign: stacked ? TextAlign.start : TextAlign.end,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!ledger)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Icon(
                          transfer ? Icons.swap_vert : category.icon,
                          color: color,
                          size: 24,
                        ),
                      ),
                    if (!ledger) const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: ledger ? 2 : null,
                            overflow: ledger ? TextOverflow.ellipsis : null,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            description,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (stacked) ...[
                            const SizedBox(height: AppSpace.xs),
                            amountText,
                          ],
                        ],
                      ),
                    ),
                    if (!stacked) ...[
                      const SizedBox(width: AppSpace.sm),
                      Flexible(fit: FlexFit.tight, child: amountText),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
