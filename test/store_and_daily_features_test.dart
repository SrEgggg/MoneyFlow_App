import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:savings_app/app/theme.dart';
import 'package:savings_app/core/utils/activity_summary.dart';
import 'package:savings_app/core/utils/amount_expression.dart';
import 'package:savings_app/core/utils/daily_insights.dart';
import 'package:savings_app/core/utils/money.dart';
import 'package:savings_app/core/utils/pin_hash.dart';
import 'package:savings_app/data/database/database.dart';
import 'package:savings_app/data/models/budget.dart';
import 'package:savings_app/data/models/enums.dart';
import 'package:savings_app/data/models/models.dart';
import 'package:savings_app/data/repositories/budget_repository.dart';
import 'package:savings_app/data/repositories/repositories.dart';
import 'package:savings_app/data/seed/seed_data.dart';
import 'package:savings_app/data/services/backup_service.dart';
import 'package:savings_app/data/services/csv_export_service.dart';
import 'package:savings_app/features/budgets/budgets_screen.dart';
import 'package:savings_app/features/home/widgets/daily_pulse_card.dart';
import 'package:savings_app/features/home/widgets/onboarding_card.dart';
import 'package:savings_app/features/home/widgets/total_savings_card.dart';
import 'package:savings_app/features/security/pin_lock_screen.dart';
import 'package:savings_app/features/settings/settings_screen.dart';
import 'package:savings_app/features/transactions/transactions_screen.dart';
import 'package:savings_app/providers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    sqfliteFfiInit();
    db = AppDatabase.forTesting(
      await databaseFactoryFfi.openDatabase(inMemoryDatabasePath),
    );
    await db.createSchemaForTesting();
    await FirstRunInitializer(db).ensureInitialized();
  });

  tearDown(() => db.close());

  group('AmountExpression', () {
    test('evaluates plain numbers and arithmetic with precedence', () {
      expect(AmountExpression.evaluate('120'), 120.0);
      expect(AmountExpression.evaluate('185 + 65'), 250.0);
      expect(AmountExpression.evaluate('450 / 2'), 225.0);
      expect(AmountExpression.evaluate('100 + 20 × 3'), 160.0);
      expect(AmountExpression.evaluate('500 − 125.5'), 374.5);
      expect(AmountExpression.evaluate('100 ÷ 3'), 33.33);
      expect(AmountExpression.hasOperator('120+5'), isTrue);
      expect(AmountExpression.hasOperator('120.50'), isFalse);
    });

    test('rejects invalid, negative, zero, divide-by-zero, and oversized inputs', () {
      expect(AmountExpression.evaluate(''), isNull);
      expect(AmountExpression.evaluate('10 + '), isNull);
      expect(AmountExpression.evaluate('10 / 0'), isNull);
      expect(AmountExpression.evaluate('5 - 10'), isNull);
      expect(AmountExpression.evaluate('0'), isNull);
      expect(AmountExpression.evaluate('1000000000'), isNull);
      expect(AmountExpression.evaluate('.'), isNull);
    });
  });

  group('PinHash', () {
    test('validates format and verifies salted SHA-256 hashes', () {
      expect(PinHash.isValidFormat('1234'), isTrue);
      expect(PinHash.isValidFormat('123'), isFalse);
      expect(PinHash.isValidFormat('12a4'), isFalse);

      final h1 = PinHash.hash('2580');
      final h2 = PinHash.hash('2580');
      expect(h1, isNot(equals(h2)));
      expect(PinHash.verify('2580', h1), isTrue);
      expect(PinHash.verify('2581', h1), isFalse);
      expect(PinHash.verify('2580', 'invalid'), isFalse);
      expect(() => PinHash.hash('abc'), throwsArgumentError);
    });
  });

  group('CsvExportService', () {
    test('escapes quotes/commas and neutralizes formula injection', () async {
      await AccountRepo(db).insert(
        const AccountRecord(
          name: 'GCash',
          type: 'ewallet',
          balance: 1000,
          color: '#22C55E',
        ),
      );
      final now = DateTime(2026, 12, 19, 10);
      await TransactionRepo(db).insert(
        TxRecord(
          amount: 150.5,
          type: TxType.expense,
          category: 'food_dining',
          account: 'GCash',
          occurredAt: now,
          notes: '=SUM(A1:A2), "special"',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final csv = await CsvExportService(db).exportTransactionsCsv();
      final lines = csv.trim().split('\n');
      expect(
        lines.first,
        'Date,Type,Category,Account,Destination Account,Amount,Currency,Notes',
      );
      expect(lines.length, 2);
      expect(lines[1], contains('150.50'));
      expect(lines[1], contains('PHP'));
      expect(lines[1], contains('"\'=SUM(A1:A2), ""special"""'));
    });
  });

  group('DailyInsights', () {
    test('computes safe-to-spend, 7-day bills, and weekly trend', () {
      final now = DateTime(2026, 12, 19, 12);
      final accounts = [
        const AccountRecord(
          name: 'Bank',
          type: 'bank',
          balance: 5000,
          color: '#10B981',
        ),
      ];
      final goals = [
        GoalRecord(
          name: 'Emergency',
          kind: GoalKind.emergency,
          icon: 'emergency',
          targetAmount: 10000,
          currentAmount: 1500,
          startedAt: now,
          status: GoalStatus.active,
        ),
        GoalRecord(
          name: 'Done goal',
          kind: GoalKind.custom,
          icon: 'flag',
          targetAmount: 500,
          currentAmount: 500,
          startedAt: now,
          status: GoalStatus.completed,
        ),
      ];
      final recurring = [
        RecurringTransactionRecord(
          id: 1,
          name: 'Internet',
          amount: 1000,
          type: TxType.expense,
          category: 'utilities',
          account: 'Bank',
          frequency: RecurringFrequency.monthly,
          startDate: now,
          nextRunAt: now.add(const Duration(days: 2)),
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
        RecurringTransactionRecord(
          id: 2,
          name: 'Later bill',
          amount: 900,
          type: TxType.expense,
          category: 'utilities',
          account: 'Bank',
          frequency: RecurringFrequency.monthly,
          startDate: now,
          nextRunAt: now.add(const Duration(days: 10)),
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
      ];
      final activity = ActivitySummary([
        TxRecord(
          amount: 750,
          type: TxType.expense,
          category: 'food_dining',
          account: 'Bank',
          occurredAt: now.subtract(const Duration(days: 1)),
          createdAt: now,
          updatedAt: now,
        ),
        TxRecord(
          amount: 1000,
          type: TxType.expense,
          category: 'food_dining',
          account: 'Bank',
          occurredAt: now.subtract(const Duration(days: 8)),
          createdAt: now,
          updatedAt: now,
        ),
      ], const []);

      final insights = DailyInsights.compute(
        accounts: accounts,
        goals: goals,
        recurring: recurring,
        activity: activity,
        now: now,
      );
      expect(insights.totalBalance, 5000);
      expect(insights.allocatedToGoals, 1500);
      expect(insights.upcomingBillsCount, 1);
      expect(insights.upcomingBillsTotal, 1000);
      expect(insights.safeToSpend, 2500);
      expect(insights.weeklyExpenses, 750);
      expect(insights.previousWeeklyExpenses, 1000);
      expect(insights.weeklyDeltaPercent, -25);
    });
  });

  test('schema v7 to v8 upgrade preserves accounts and enables device prefs', () async {
    await AccountRepo(db).insert(
      const AccountRecord(
        name: 'Wallet',
        type: 'cash',
        balance: 500,
        color: '#22C55E',
      ),
    );
    final rawDb = await db.database;
    await rawDb.execute('DROP TABLE device_preferences');
    await db.upgradeForTesting(7);

    final prefsRepo = DevicePrefsRepo(db);
    await prefsRepo.setHideBalances(true);
    await prefsRepo.setPinHash(PinHash.hash('1357'));
    await prefsRepo.setOnboardingDismissed(true);
    await prefsRepo.rememberEntryDefaults(
      account: 'Wallet',
      type: TxType.expense,
      category: 'food_dining',
    );
    await prefsRepo.setDailyReminderTime('21:00');

    final loaded = await prefsRepo.load();
    expect(loaded.hideBalances, isTrue);
    expect(PinHash.verify('1357', loaded.pinHash!), isTrue);
    expect(loaded.onboardingDismissed, isTrue);
    expect(loaded.lastAccount, 'Wallet');
    expect(loaded.lastExpenseCategory, 'food_dining');
    expect(loaded.dailyReminderTime, '21:00');
    expect((await AccountRepo(db).all()).single.balance, 500);

    await db.wipe();
    final afterWipe = await prefsRepo.load();
    expect(afterWipe.hasPin, isFalse);
    expect(afterWipe.hideBalances, isFalse);
    expect(afterWipe.onboardingDismissed, isFalse);
  });

  testWidgets('OnboardingCard displays when empty and hides on Dismiss', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWith((_) async => db)],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      await container.read(databaseProvider.future);
      await container.read(settingsProvider.future);
      await container.read(accountsProvider.future);
      await container.read(devicePrefsProvider.future);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: SingleChildScrollView(child: OnboardingCard())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Get started with MoneyFlow'), findsOneWidget);
    await tester.tap(find.text('Dismiss'));
    await tester.runAsync(
      () => container.read(devicePrefsProvider.future),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.text('Get started with MoneyFlow'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('TotalSavingsCard toggles hidden balance mask', (tester) async {
    await tester.runAsync(
      () => AccountRepo(db).insert(
        const AccountRecord(
          name: 'Wallet',
          type: 'cash',
          balance: 12345,
          color: '#22C55E',
        ),
      ),
    );
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWith((_) async => db)],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      await container.read(databaseProvider.future);
      await container.read(settingsProvider.future);
      await container.read(accountsProvider.future);
      await container.read(devicePrefsProvider.future);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: TotalSavingsCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('₱12,345'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide balances'));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.text('••••••'), findsOneWidget);
    expect(find.text('₱12,345'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('PinLockScreen unlocks only on matching PIN', (tester) async {
    var unlocked = false;
    final hash = PinHash.hash('4321');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: PinLockScreen(pinHash: hash, onUnlocked: () => unlocked = true),
      ),
    );
    for (final d in ['1', '1', '1', '1']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    expect(unlocked, isFalse);
    expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);

    for (final d in ['4', '3', '2', '1']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    expect(unlocked, isTrue);
  });

  testWidgets('SettingsScreen exposes store and privacy controls', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWith((_) async => db)],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      await container.read(databaseProvider.future);
      await container.read(settingsProvider.future);
      await container.read(devicePrefsProvider.future);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    for (final label in [
      'Hide balances on Home',
      'App PIN lock',
      'Export CSV',
      'Privacy policy',
      'Open-source licenses',
      'Diagnostic log',
      'Support & feedback',
    ]) {
      await tester.scrollUntilVisible(find.text(label), 250, scrollable: list);
      await tester.ensureVisible(find.text(label));
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    expect(find.text('Set your name'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Set your name'),
      -250,
      scrollable: list,
    );
    expect(find.text('Set your name'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('expanded currencies format properly and pass backup validation', () async {
    expect(const MoneyFormatter('EUR').format(1250), '€1,250');
    expect(const MoneyFormatter('GBP').format(99.5), '£99.50');
    expect(const MoneyFormatter('JPY').format(500), '¥500');
    expect(const MoneyFormatter('SGD').format(12), 'S\$12');

    await SettingsRepo(db).save(
      const SettingsRecord(displayName: 'Alex', cutoffHour: 3, currency: 'EUR'),
    );
    final backup = BackupService(db);
    final raw = await backup.exportJsonString();
    await backup.restoreFromJsonString(raw);
    expect((await SettingsRepo(db).load()).currency, 'EUR');
  });

  test('QuickTemplate and archived accounts persist in DevicePrefsRepo', () async {
    final repo = DevicePrefsRepo(db);
    const tpl = QuickTemplate(
      id: 'coffee_150',
      label: 'Coffee',
      amount: 150,
      type: TxType.expense,
      category: 'food_dining',
      account: 'Cash',
      notes: 'Coffee',
    );
    await repo.saveTemplates([tpl]);
    await repo.saveArchivedAccounts({'Old Bank'});

    final loaded = await repo.load();
    expect(loaded.templates.length, 1);
    expect(loaded.templates.single.label, 'Coffee');
    expect(loaded.archivedAccounts, contains('Old Bank'));
  });

  testWidgets('TransactionsScreen renders Cashbook table, account switcher, and sticky footer', (
    tester,
  ) async {
    final now = DateTime(2026, 10, 25, 14);
    await tester.runAsync(() async {
      await AccountRepo(db).insert(
        const AccountRecord(
          name: 'On Hand',
          type: 'cash',
          balance: 1000,
          color: '#22C55E',
        ),
      );
      await TransactionRepo(db).insert(
        TxRecord(
          amount: 500,
          type: TxType.income,
          category: 'salary',
          account: 'On Hand',
          occurredAt: now,
          notes: 'PNB Withdraw',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await TransactionRepo(db).insert(
        TxRecord(
          amount: 120,
          type: TxType.expense,
          category: 'transport',
          account: 'On Hand',
          occurredAt: now,
          notes: 'Motor Cab',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWith((_) async => db)],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      await container.read(databaseProvider.future);
      await container.read(settingsProvider.future);
      await container.read(accountsProvider.future);
      await container.read(transactionsProvider.future);
      await container.read(devicePrefsProvider.future);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const TransactionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('All accounts'), findsOneWidget);
    expect(find.text('Motor Cab'), findsOneWidget);
    expect(find.text('PNB Withdraw'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('₱380'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('DailyPulseCard opens Safe to spend breakdown sheet on tap', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 19, 12);
    await tester.runAsync(() async {
      await AccountRepo(db).insert(
        const AccountRecord(
          name: 'Cash',
          type: 'cash',
          balance: 5000,
          color: '#22C55E',
        ),
      );
      await GoalRepo(db).insert(
        GoalRecord(
          name: 'Laptop',
          kind: GoalKind.custom,
          icon: 'flag',
          targetAmount: 10000,
          currentAmount: 2000,
          startedAt: now,
          status: GoalStatus.active,
        ),
      );
    });
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWith((_) async => db),
        activityClockProvider.overrideWith((_) => Stream.value(now)),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      await container.read(databaseProvider.future);
      await container.read(settingsProvider.future);
      await container.read(accountsProvider.future);
      await container.read(goalsProvider.future);
      await container.read(recurringProvider.future);
      await container.read(activityProvider.future);
      await container.read(devicePrefsProvider.future);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: DailyPulseCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('₱3,000'), findsOneWidget);
    await tester.tap(find.text('Safe to spend'));
    await tester.pumpAndSettle();
    expect(find.text('Safe to spend breakdown'), findsOneWidget);
    expect(find.text('Active goal allocations'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('BudgetsScreen excludes pinned past-month budgets', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 19, 12);
    await tester.runAsync(() async {
      final repo = BudgetRepo(db);
      await repo.insert(
        BudgetRecord(
          category: 'food_dining',
          amount: 3000,
          monthKey: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repo.insert(
        BudgetRecord(
          category: 'shopping',
          amount: 9000,
          monthKey: '2026-01',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWith((_) async => db),
        activityClockProvider.overrideWith((_) => Stream.value(now)),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      await container.read(databaseProvider.future);
      await container.read(settingsProvider.future);
      await container.read(budgetsProvider.future);
      await container.read(transactionsProvider.future);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light, home: const BudgetsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Food & Dining'), findsOneWidget);
    expect(find.text('Shopping'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
