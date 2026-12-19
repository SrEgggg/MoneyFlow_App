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
  Widget build(BuildContext context, WidgetRef ref) {
    final hideBalances =
        ref.watch(devicePrefsProvider).valueOrNull?.hideBalances ?? false;
    return ref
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
            final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
            final actionButton = TextButton(
              style: TextButton.styleFrom(
                foregroundColor: foreground,
                backgroundColor: foreground.withValues(
                  alpha: dark ? 0.14 : 0.08,
                ),
                minimumSize: const Size(48, 40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: () => context.push(Routes.accounts),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      accounts.isEmpty ? 'Add account' : 'Accounts',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            );
            final eyeButton = IconButton(
              tooltip: hideBalances ? 'Show balances' : 'Hide balances',
              color: foreground,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(
                hideBalances
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () =>
                  ref.read(devicePrefsProvider.notifier).toggleHideBalances(),
            );
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.card),
                color: dark ? colors.primary : AppColorsLight.balanceCard,
              ),
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (largeText) ...[
                    Text(
                      'Current Balance',
                      style: Theme.of(
                        context,
                      ).textTheme.titleMedium?.copyWith(color: foreground),
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [eyeButton, actionButton],
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Current Balance',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: foreground),
                          ),
                        ),
                        eyeButton,
                        actionButton,
                      ],
                    ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    hideBalances ? '••••••' : Money.of(context).format(total),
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
}
