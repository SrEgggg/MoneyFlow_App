import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/utils/pin_hash.dart';
import '../../providers.dart';
import '../database/database.dart';
import '../models/enums.dart';

/// Device-local preferences kept outside `settings` and outside plain JSON
/// backups so optional PIN hashes and UX state never leak into exports.
class DevicePrefs {
  final bool hideBalances;
  final String? pinHash;
  final bool onboardingDismissed;
  final String? lastAccount;
  final String? lastExpenseCategory;
  final String? lastIncomeCategory;
  final String? dailyReminderTime;

  const DevicePrefs({
    this.hideBalances = false,
    this.pinHash,
    this.onboardingDismissed = false,
    this.lastAccount,
    this.lastExpenseCategory,
    this.lastIncomeCategory,
    this.dailyReminderTime,
  });

  bool get hasPin => pinHash != null && pinHash!.isNotEmpty;

  DevicePrefs copyWith({
    bool? hideBalances,
    Object? pinHash = _unchanged,
    bool? onboardingDismissed,
    Object? lastAccount = _unchanged,
    Object? lastExpenseCategory = _unchanged,
    Object? lastIncomeCategory = _unchanged,
    Object? dailyReminderTime = _unchanged,
  }) => DevicePrefs(
    hideBalances: hideBalances ?? this.hideBalances,
    pinHash: identical(pinHash, _unchanged) ? this.pinHash : pinHash as String?,
    onboardingDismissed: onboardingDismissed ?? this.onboardingDismissed,
    lastAccount: identical(lastAccount, _unchanged)
        ? this.lastAccount
        : lastAccount as String?,
    lastExpenseCategory: identical(lastExpenseCategory, _unchanged)
        ? this.lastExpenseCategory
        : lastExpenseCategory as String?,
    lastIncomeCategory: identical(lastIncomeCategory, _unchanged)
        ? this.lastIncomeCategory
        : lastIncomeCategory as String?,
    dailyReminderTime: identical(dailyReminderTime, _unchanged)
        ? this.dailyReminderTime
        : dailyReminderTime as String?,
  );
}

const Object _unchanged = Object();

class DevicePrefsRepo {
  static const _kHideBalances = 'hide_balances';
  static const _kPinHash = 'pin_hash';
  static const _kOnboardingDismissed = 'onboarding_dismissed';
  static const _kLastAccount = 'last_account';
  static const _kLastExpenseCategory = 'last_expense_category';
  static const _kLastIncomeCategory = 'last_income_category';
  static const _kDailyReminderTime = 'daily_reminder_time';

  final AppDatabase db;
  DevicePrefsRepo(this.db);

  Future<Database> _ready() async {
    final database = await db.database;
    await database.execute(devicePreferencesSchema);
    return database;
  }

  Future<DevicePrefs> load() async {
    final database = await _ready();
    final rows = await database.query('device_preferences');
    final map = <String, String>{
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
    return DevicePrefs(
      hideBalances: map[_kHideBalances] == '1',
      pinHash: map[_kPinHash],
      onboardingDismissed: map[_kOnboardingDismissed] == '1',
      lastAccount: map[_kLastAccount],
      lastExpenseCategory: map[_kLastExpenseCategory],
      lastIncomeCategory: map[_kLastIncomeCategory],
      dailyReminderTime: map[_kDailyReminderTime],
    );
  }

  Future<void> _set(String key, String? value) async {
    final database = await _ready();
    if (value == null || value.isEmpty) {
      await database.delete(
        'device_preferences',
        where: 'key = ?',
        whereArgs: [key],
      );
    } else {
      await database.insert(
        'device_preferences',
        {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> setHideBalances(bool value) =>
      _set(_kHideBalances, value ? '1' : '0');

  Future<void> setPinHash(String? hash) => _set(_kPinHash, hash);

  Future<void> setOnboardingDismissed(bool value) =>
      _set(_kOnboardingDismissed, value ? '1' : '0');

  Future<void> rememberEntryDefaults({
    required String account,
    required TxType type,
    required String category,
  }) async {
    await _set(_kLastAccount, account);
    if (type == TxType.income) {
      await _set(_kLastIncomeCategory, category);
    } else if (type == TxType.expense) {
      await _set(_kLastExpenseCategory, category);
    }
  }

  Future<void> setDailyReminderTime(String? hhmm) =>
      _set(_kDailyReminderTime, hhmm);
}

class DevicePrefsNotifier extends AsyncNotifier<DevicePrefs> {
  @override
  Future<DevicePrefs> build() => ref.watch(devicePrefsRepoProvider).load();

  Future<void> _update(
    Future<void> Function(DevicePrefsRepo repo) write,
    DevicePrefs Function(DevicePrefs current) next,
  ) async {
    final repo = ref.read(devicePrefsRepoProvider);
    await write(repo);
    final current = state.valueOrNull ?? const DevicePrefs();
    state = AsyncData(next(current));
  }

  Future<void> toggleHideBalances() async {
    final current = state.valueOrNull ?? const DevicePrefs();
    await setHideBalances(!current.hideBalances);
  }

  Future<void> setHideBalances(bool value) => _update(
    (repo) => repo.setHideBalances(value),
    (c) => c.copyWith(hideBalances: value),
  );

  Future<void> setPin(String? pin) async {
    final hash = pin == null ? null : PinHash.hash(pin);
    await _update((repo) => repo.setPinHash(hash), (c) => c.copyWith(pinHash: hash));
  }

  Future<void> dismissOnboarding() => _update(
    (repo) => repo.setOnboardingDismissed(true),
    (c) => c.copyWith(onboardingDismissed: true),
  );

  Future<void> rememberEntryDefaults({
    required String account,
    required TxType type,
    required String category,
  }) => _update(
    (repo) => repo.rememberEntryDefaults(
      account: account,
      type: type,
      category: category,
    ),
    (c) => type == TxType.income
        ? c.copyWith(lastAccount: account, lastIncomeCategory: category)
        : type == TxType.expense
        ? c.copyWith(lastAccount: account, lastExpenseCategory: category)
        : c.copyWith(lastAccount: account),
  );

  Future<void> setDailyReminderTime(String? hhmm) => _update(
    (repo) => repo.setDailyReminderTime(hhmm),
    (c) => c.copyWith(dailyReminderTime: hhmm),
  );
}
