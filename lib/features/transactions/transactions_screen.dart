import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_ui.dart';
import '../../data/models/enums.dart';
import '../../data/models/models.dart';
import '../../providers.dart';
import '../accounts/money_movement_dialog.dart';
import 'widgets/cashbook_row.dart';
import 'widgets/quick_add_form.dart';
import 'widgets/transaction_list.dart';

/// Main Transactions / Activity tab with Quick Add and Cashbook History sub-tabs.
class TransactionsScreen extends ConsumerStatefulWidget {
  final bool showHistory;
  const TransactionsScreen({super.key, this.showHistory = true});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  TxType _entryType = TxType.expense;
  String? _selectedAccount;
  bool _cashbookMode = true;
  ({int income, int expenses, int count}) _totals = (
    income: 0,
    expenses: 0,
    count: 0,
  );

  @override
  void initState() {
    super.initState();
    _tab = TabController(
      length: 2,
      initialIndex: widget.showHistory ? 1 : 0,
      vsync: this,
    );
    _tab.addListener(_tabChanged);
  }

  @override
  void didUpdateWidget(covariant TransactionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showHistory != oldWidget.showHistory) {
      _tab.index = widget.showHistory ? 1 : 0;
    }
  }

  void _tabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tab.removeListener(_tabChanged);
    _tab.dispose();
    super.dispose();
  }

  Future<void> _pickAccountFilter(
    BuildContext context,
    List<AccountRecord> accounts,
    bool hideBalances,
  ) async {
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                'Switch account',
                style: Theme.of(c).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: const Text('All accounts'),
              trailing: _selectedAccount == null
                  ? Icon(Icons.check, color: Theme.of(c).colorScheme.primary)
                  : null,
              onTap: () => Navigator.pop(c, '__ALL__'),
            ),
            for (final a in accounts)
              ListTile(
                leading: const Icon(Icons.wallet_outlined),
                title: Text(a.name),
                subtitle: Text(
                  hideBalances ? '••••••' : Money.of(c).format(a.balance),
                ),
                trailing: _selectedAccount == a.name
                    ? Icon(Icons.check, color: Theme.of(c).colorScheme.primary)
                    : null,
                onTap: () => Navigator.pop(c, a.name),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _selectedAccount = chosen == '__ALL__' ? null : chosen;
    });
  }

  @override
  Widget build(BuildContext context) {
    final txsAsync = ref.watch(transactionsProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final prefs = ref.watch(devicePrefsProvider).valueOrNull;
    final hideBalances = prefs?.hideBalances ?? false;
    final archived = prefs?.archivedAccounts ?? const <String>{};
    final allAccounts = accountsAsync.valueOrNull ?? const <AccountRecord>[];
    final activeAccounts = allAccounts
        .where((a) => !archived.contains(a.name))
        .toList();
    final usableAccounts = activeAccounts.isNotEmpty
        ? activeAccounts
        : allAccounts;

    final showStickySummary =
        MediaQuery.textScalerOf(context).scale(14) <= 20 &&
        MediaQuery.sizeOf(context).height >= 540;

    return Scaffold(
      appBar: AppBar(
        title: Semantics(
          button: true,
          label: 'Switch account filter',
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: allAccounts.isEmpty
                ? null
                : () => _pickAccountFilter(context, allAccounts, hideBalances),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _selectedAccount ?? 'All accounts',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (allAccounts.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down, size: 22),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          if (_tab.index == 1)
            IconButton(
              tooltip: _cashbookMode
                  ? 'Switch to list view'
                  : 'Switch to cashbook table',
              icon: Icon(
                _cashbookMode
                    ? Icons.view_agenda_outlined
                    : Icons.table_rows_outlined,
              ),
              onPressed: () => setState(() => _cashbookMode = !_cashbookMode),
            ),
          IconButton(
            tooltip: 'Calendar view',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => context.go(Routes.performance),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              controller: _tab,
              indicatorColor: Theme.of(context).colorScheme.primary,
              labelColor: Theme.of(context).colorScheme.onSurface,
              unselectedLabelColor: Theme.of(
                context,
              ).colorScheme.onSurfaceVariant,
              indicatorSize: TabBarIndicatorSize.label,
              labelStyle: Theme.of(context).textTheme.labelLarge,
              tabs: const [
                Tab(text: 'Quick Add'),
                Tab(text: 'History'),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _tab.index != 1
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        for (final type in [TxType.income, TxType.expense]) ...[
                          if (type == TxType.expense) const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: type == TxType.income
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.error,
                                foregroundColor: type == TxType.income
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(context).colorScheme.onError,
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: () {
                                setState(() => _entryType = type);
                                _tab.animateTo(0);
                              },
                              icon: Icon(
                                type == TxType.income
                                    ? Icons.add
                                    : Icons.remove,
                              ),
                              label: Text(
                                type == TxType.income ? 'Income' : 'Expense',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        if (usableAccounts.length >= 2) ...[
                          const SizedBox(width: 8),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) =>
                                  MoneyMovementDialog(accounts: usableAccounts),
                            ),
                            child: Icon(
                              Icons.swap_horiz,
                              color: transferColor(context),
                              semanticLabel: 'Transfer',
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (showStickySummary)
                      CashbookStickyFooter(
                        incomeCents: _totals.income,
                        expensesCents: _totals.expenses,
                        hideBalances: hideBalances,
                      ),
                  ],
                ),
              ),
            ),
      body: TabBarView(
        controller: _tab,
        children: [
          accountsAsync.when(
            data: (_) => QuickAddForm(
              key: ValueKey(_entryType),
              initialType: _entryType,
              accounts: usableAccounts,
              onSaved: () => _tab.animateTo(1),
            ),
            loading: () => const LoadingPlaceholder(lines: 4),
            error: (_, __) => InlineNotice(
              message:
                  'Could not load accounts. Your saved data has not been changed.',
              actionLabel: 'Try again',
              onAction: () => ref.invalidate(accountsProvider),
            ),
          ),
          txsAsync.when(
            data: (txs) => TransactionList(
              txs: txs,
              accountFilter: _selectedAccount,
              onAccountFilterChanged: (acc) =>
                  setState(() => _selectedAccount = acc),
              cashbookTable: _cashbookMode,
              showSummaryCard: !showStickySummary,
              onTotalsChanged: (t) => setState(() => _totals = t),
              onTap: (tx) {
                if (tx.id != null) {
                  context.push(Routes.transactionDetail(tx.id!));
                }
              },
            ),
            loading: () => const LoadingPlaceholder(lines: 4),
            error: (_, __) => InlineNotice(
              message:
                  'Could not load transactions. Your saved data has not been changed.',
              actionLabel: 'Try again',
              onAction: () => ref.invalidate(transactionsProvider),
            ),
          ),
        ],
      ),
    );
  }
}
