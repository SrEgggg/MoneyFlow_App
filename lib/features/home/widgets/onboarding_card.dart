import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../core/widgets/section_card.dart';
import '../../../providers.dart';

/// Guided 3-step setup card shown on Home when the user has no accounts yet
/// and has not dismissed onboarding.
class OnboardingCard extends ConsumerWidget {
  const OnboardingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).valueOrNull;
    final prefs = ref.watch(devicePrefsProvider).valueOrNull;
    final settings = ref.watch(settingsProvider).valueOrNull;
    if (accounts == null ||
        accounts.isNotEmpty ||
        prefs == null ||
        prefs.onboardingDismissed) {
      return const SizedBox.shrink();
    }
    final currency = settings?.currency ?? 'PHP';

    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: SectionCard(
        title: 'Get started with MoneyFlow',
        subtitle: 'Set up your tracker in under a minute.',
        trailing: TextButton(
          onPressed: () async {
            await ref.read(devicePrefsProvider.notifier).dismissOnboarding();
          },
          child: const Text('Dismiss'),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Display currency',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: AppSpace.xs),
            Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: [
                for (final option in const [
                  ('PHP', 'PHP (₱)'),
                  ('USD', 'USD (\$)'),
                  ('EUR', 'EUR (€)'),
                  ('GBP', 'GBP (£)'),
                  ('SGD', 'SGD (S\$)'),
                ])
                  ChoiceChip(
                    label: Text(option.$2),
                    selected: currency == option.$1,
                    onSelected: (_) async {
                      if (settings == null || settings.currency == option.$1) {
                        return;
                      }
                      try {
                        await ref
                            .read(settingsProvider.notifier)
                            .save(settings.copyWith(currency: option.$1));
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not update currency.'),
                            ),
                          );
                        }
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            _OnboardingStep(
              step: '1',
              title: 'Add your first account',
              subtitle: 'Cash wallet, bank, or e-wallet.',
              actionLabel: 'Add account',
              onTap: () => context.push(Routes.accounts),
            ),
            const SizedBox(height: AppSpace.sm),
            const _OnboardingStep(
              step: '2',
              title: 'Record an income or expense',
              subtitle: 'Transfers move money without skewing spending totals.',
            ),
            const SizedBox(height: AppSpace.sm),
            _OnboardingStep(
              step: '3',
              title: 'Create a savings goal',
              subtitle: 'Allocations track progress separately from balances.',
              actionLabel: 'New goal',
              onTap: () => context.push(Routes.createGoal),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingStep extends StatelessWidget {
  final String step;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onTap;

  const _OnboardingStep({
    required this.step,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Text(
            step,
            style: TextStyle(
              color: colors.primary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              if (actionLabel != null && onTap != null)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(48, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onTap,
                  child: Text(actionLabel!),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
