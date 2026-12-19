import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/utils/pin_hash.dart';
import '../../providers.dart';
import '../database/database.dart';
import '../models/enums.dart';

/// Saved one-tap Quick Add preset stored locally in `device_preferences`.
class QuickTemplate {
  final String id;
  final String label;
  final double amount;
  final TxType type;
  final String category;
  final String account;
  final String? notes;

  const QuickTemplate({
    required this.id,
    required this.label,
    required this.amount,
    required this.type,
    required this.category,
    required this.account,
    this.notes,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'amount': amount,
    'type': type.id,
    'category': category,
    'account': account,
    'notes': notes,
  };

  factory QuickTemplate.fromJson(Map<String, dynamic> map) => QuickTemplate(
    id: map['id'] as String,
    label: map['label'] as String,
    amount: (map['amount'] as num).toDouble(),
    type: TxType.fromId(map['type'] as String),
    category: map['category'] as String,
    account: map['account'] as String,
    notes: map['notes'] as String?,
  );
}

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
  final List<QuickTemplate> templates;
  final Set<String> archivedAccounts;

  const DevicePrefs({
    this.hideBalances = false,
    this.pinHash,
    this.onboardingDismissed = false,
    this.lastAccount,
    this.lastExpenseCategory,
    this.lastIncomeCategory,
    this.dailyReminderTime,
    this.templates = const [],
    this.archivedAccounts = const {},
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
    List<QuickTemplate>? templates,
    Set<String>? archivedAccounts,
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
    templates: templates ?? this.templates,
    archivedAccounts: archivedAccounts ?? this.archivedAccounts,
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
  static const _kQuickTemplates = 'quick_templates';
  static const _kArchivedAccounts = 'archived_accounts';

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
      templates: _decodeTemplates(map[_kQuickTemplates]),
      archivedAccounts: _decodeStrings(map[_kArchivedAccounts]),
    );
  }

  static List<QuickTemplate> _decodeTemplates(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final item in list)
          if (item is Map<String, dynamic>) QuickTemplate.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Set<String> _decodeStrings(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const {};
      return {for (final item in list) if (item is String) item};
    } catch (_) {
      return const {};
    }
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

  Future<void> saveTemplates(List<QuickTemplate> templates) => _set(
    _kQuickTemplates,
    templates.isEmpty
        ? null
        : jsonEncode([for (final t in templates) t.toJson()]),
  );

  Future<void> saveArchivedAccounts(Set<String> archived) => _set(
    _kArchivedAccounts,
    archived.isEmpty ? null : jsonEncode(archived.toList()..sort()),
  );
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

  Future<void> saveTemplate(QuickTemplate template) async {
    final current = state.valueOrNull ?? const DevicePrefs();
    final updated = [
      template,
      ...current.templates.where(
        (t) =>
            t.id != template.id &&
            !(t.label.toLowerCase() == template.label.toLowerCase() &&
                t.amount == template.amount &&
                t.type == template.type),
      ),
    ].take(6).toList();
    await _update(
      (repo) => repo.saveTemplates(updated),
      (c) => c.copyWith(templates: updated),
    );
  }

  Future<void> removeTemplate(String id) async {
    final current = state.valueOrNull ?? const DevicePrefs();
    final updated = current.templates.where((t) => t.id != id).toList();
    await _update(
      (repo) => repo.saveTemplates(updated),
      (c) => c.copyWith(templates: updated),
    );
  }

  Future<void> setAccountArchived(String accountName, bool archived) async {
    final current = state.valueOrNull ?? const DevicePrefs();
    final updated = Set<String>.from(current.archivedAccounts);
    if (archived) {
      updated.add(accountName);
    } else {
      updated.remove(accountName);
    }
    await _update(
      (repo) => repo.saveArchivedAccounts(updated),
      (c) => c.copyWith(archivedAccounts: updated),
    );
  }
}
