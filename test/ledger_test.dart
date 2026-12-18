import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:savings_app/app/theme.dart';
import 'package:savings_app/core/utils/ledger_period.dart';
import 'package:savings_app/data/models/enums.dart';
import 'package:savings_app/data/models/models.dart';
import 'package:savings_app/features/transactions/widgets/transaction_list.dart';
import 'package:savings_app/features/transactions/widgets/tx_list_tile.dart';

void main() {
  testWidgets('ledger avoids repeating a category when there is no note', (
    tester,
  ) async {
    final date = DateTime(2026, 10, 27);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TxListTile(
            ledger: true,
            onTap: () {},
            tx: TxRecord(
              amount: 20,
              type: TxType.expense,
              category: 'other',
              account: 'Cash',
              occurredAt: date,
              createdAt: date,
              updatedAt: date,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Cash'), findsOneWidget);
    expect(find.textContaining('Cash ·'), findsNothing);
  });

  testWidgets('expanded ledger filters fit a small phone at large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final date = DateTime(2026, 10, 27);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: TransactionList(
              now: date,
              onTap: (_) {},
              txs: [
                TxRecord(
                  amount: 1250.50,
                  type: TxType.expense,
                  category: 'other',
                  account: 'Cash',
                  occurredAt: date,
                  createdAt: date,
                  updatedAt: date,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Filters'));
    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start'));
    expect(find.text('End'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('calendar periods use exclusive end dates and Monday weeks', () {
    final now = DateTime(2026, 1, 1);
    expect(LedgerPeriod.week.contains(DateTime(2025, 12, 29), now), isTrue);
    expect(LedgerPeriod.week.contains(DateTime(2026, 1, 5), now), isFalse);
    expect(LedgerPeriod.month.contains(DateTime(2026, 2, 1), now), isFalse);
    expect(LedgerPeriod.year.contains(DateTime(2025, 12, 31), now), isFalse);
    expect(
      LedgerPeriod.day.contains(DateTime(2026, 1, 1, 23, 59), now),
      isTrue,
    );
    expect(
      LedgerPeriod.month.contains(DateTime(2024, 2, 29), DateTime(2024, 2, 1)),
      isTrue,
    );
  });

  testWidgets('ledger totals follow period and search, excluding transfers', (
    tester,
  ) async {
    final now = DateTime(2026, 10, 26);
    TxRecord tx(TxType type, double amount, DateTime date, String note) =>
        TxRecord(
          amount: amount,
          type: type,
          category: 'other',
          account: 'Cash',
          destinationAccount: type == TxType.transfer ? 'Bank' : null,
          occurredAt: date,
          createdAt: date,
          updatedAt: date,
          notes: note,
        );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: TransactionList(
            now: now,
            onTap: (_) {},
            txs: [
              tx(TxType.expense, 20, now, 'Bus fare'),
              tx(TxType.income, 100, now, 'Salary'),
              tx(TxType.transfer, 900, now, 'Move'),
              tx(TxType.expense, 10, DateTime(2026, 10, 25), 'Yesterday'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('₱70'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Daily'));
    await tester.pumpAndSettle();
    expect(find.text('₱80'), findsOneWidget);
    expect(find.text('₱70'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Bus fare');
    await tester.pumpAndSettle();
    expect(find.text('-₱20'), findsWidgets);
    expect(
      find.text('1 entry · Transfers excluded from totals'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
