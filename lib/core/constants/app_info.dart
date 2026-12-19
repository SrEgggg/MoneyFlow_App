/// Store metadata and in-app policy constants shared across Settings.
const String kAppVersion = '4.0.0';
const String kAppSupportUrl = 'https://github.com/SrEgggg/MoneyFlow_App/issues';
const String kPrivacyPolicyUrl =
    'https://github.com/SrEgggg/MoneyFlow_App/blob/main/docs/PRIVACY_POLICY.md';

const String kPrivacyPolicyBody = '''
MoneyFlow is a 100% local, offline personal finance tracker.

• Data collection: MoneyFlow does not collect, upload, sell, or share any personal or financial data. There are no accounts, ads, or analytics trackers.

• Local storage: All accounts, transactions, goals, notes, budgets, and preferences stay on your device in SQLite. Your optional app lock PIN is stored only as a salted hash and is never included in backups.

• Photos & files: Photo access is optional and used only when you pick a goal image (re-encoded locally to strip metadata). File access is used only when you manually export a JSON backup, export CSV, or restore a backup.

• Exports: Exported JSON backups and CSV files are readable and not encrypted. Store them somewhere private.

• Deletion: You can remove everything anytime via Settings → Data → Clear all data, or by uninstalling the app.
''';
