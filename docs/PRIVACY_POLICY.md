# MoneyFlow Privacy Policy

**Last updated:** December 19, 2026

MoneyFlow is a local, offline personal finance and savings tracker. Your privacy is built into the architecture: the app has no backend server, no user accounts, no cloud sync, no advertising, and no analytics tracking.

## Data We Collect

MoneyFlow does **not** collect, transmit, or share any personal or financial data with the developer or any third party.

## Data Stored on Your Device

All records you enter are stored locally inside a SQLite database on your device:

- Accounts, balances, and transaction history
- Savings goals, contributions, and optional goal photos you select
- Budgets, recurring transaction rules, custom categories, journal entries, and preferences
- Optional app lock PIN hash (stored locally as a salted SHA-256 hash; never exported in backups)

A small in-memory diagnostic log records unexpected application error types during a session to help troubleshoot issues. It does not transmit data automatically and avoids recording raw financial amounts or notes.

## Permissions

- **Photo Library / Gallery (optional):** Used only when you choose to attach a photo to a savings goal. Selected photos are re-encoded locally to strip source metadata and keep file sizes bounded.
- **Files / Document Picker (optional):** Used only when you explicitly choose to export a JSON backup, export a CSV spreadsheet, or restore a backup file.

## Backups and Exports

- Exported JSON backups contain readable financial records, notes, and goal photos. They are **not** password encrypted; keep them private.
- Exported CSV files contain readable transaction records suitable for spreadsheet apps.
- Exports leave the app only when you explicitly save or share them.
- Clearing all data inside the app removes local database records, but does not delete files you previously exported.

## Data Retention and Deletion

You control your data completely. You can edit or delete individual records inside the app, clear all data from **Settings → Data → Clear all data**, or uninstall the app to remove all local app storage.

## Children's Privacy

MoneyFlow does not knowingly collect data from anyone, including children.

## Changes to This Policy

If the app's behavior or data handling changes in a future version, this policy will be updated accordingly.

## Contact & Support

If you have questions or feedback, please open an issue at:
https://github.com/SrEgggg/MoneyFlow_App/issues
