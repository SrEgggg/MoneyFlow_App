import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../providers.dart';

/// Current account snapshots; cash flow is not a historical balance ledger.
class TotalSavingsCard extends ConsumerWidget {
  const TotalSavingsCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(accountsProvider)
      .when(
        loading: () => const LoadingPlaceholder(),
        error: (_, __) => InlineNotice(
          message:
              'Could not load balances. Your saved accounts are unchanged.',
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(accountsProvider),
        ),
        data: (accounts) {
          final total = accounts.fold<double>(0, (sum, a) => sum + a.balance);
          final colors = Theme.of(context).colorScheme;
          final dark = Theme.of(context).brightness == Brightness.dark;
          final foreground = dark ? colors.onPrimary : colors.onSurface;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              color: dark ? colors.primary : AppColorsLight.balanceCard,
            ),
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Current Balance',
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(color: foreground),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: foreground,
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => context.push(Routes.accounts),
                      child: Text(
                        accounts.isEmpty ? 'Add account' : 'Accounts',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  Money.of(context).format(total),
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  accounts.isEmpty
                      ? 'Add an account to start tracking your balance.'
                      : 'Across ${accounts.length} ${accounts.length == 1 ? 'account' : 'accounts'}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: foreground),
                ),
              ],
            ),
          );
        },
      );
}
