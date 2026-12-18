# Maintaining MoneyFlow

The app uses Riverpod for state, GoRouter for navigation and handwritten SQLite queries through sqflite. Keep UI changes separate from financial mutations: repositories own validation and atomic balance updates; shared utilities own money formatting and goal recommendations.

## Financial and storage rules

- Transfers subtract from one account and add to another atomically. They are excluded from income and expense totals.
- Goal contributions track allocations of existing money. They do not change account balances.
- Amount validation rejects non-finite, negative or unsupported precision values as appropriate. Money operations use integer centavos while retaining compatible SQLite REAL columns.
- Schema version 7 preserves existing records, adds duplicate account-name guards and corrects small rounding residues in goal amounts. Do not reset databases to apply future migrations.
- Legacy duplicate account names are not merged automatically. References use account names, so ambiguous historical ownership requires reconciliation. Account deletion is blocked when history depends on it.
- Calendar and Overview use calendar dates. Budgets, reviews and advanced analytics use the configured financial-day cutoff. Preserve that distinction when adding summaries.
- Transaction storage success is separate from analytics refresh success. A failed refresh must not prompt the user to insert an already-saved transaction again.
- Recurring rules catch up missed postings at startup or through Run Due, with a bounded batch. They are actual recorded transactions, not payment instructions or background notifications.

## Backups

Format 7 includes transaction revisions and goal photos. Validate the complete envelope, tables, values and references before replacing any data. Restore is atomic; cancellation must leave data unchanged. Older supported formats have version-specific missing-table rules. Export reads a consistent database snapshot.

Backups are plain JSON. Never add a real export to the repository as a fixture. Use synthetic data in isolated test databases. Settings reset does not remove user-managed exports or older internal snapshots.

## Verification

Run `flutter pub get`, `flutter analyze`, `flutter test --reporter expanded` and `flutter build apk --debug` after relevant changes. Database tests use SQLite FFI; widget tests supply controlled clocks and fixtures. The layout tests cover ten screens across five size/text-scale configurations in both themes.

Layout tests also write previews under ignored `build/qa/`. They resolve fonts from the installed Flutter SDK. The README uses selected synthetic-data renders copied into `docs/screenshots/`; refresh those files after a visible UI change.

Keep all platform source folders and `pubspec.lock`. Generated caches, build products, IDE state, local SDK paths and signing credentials belong outside version control. Do not remove native launcher assets just because multiple sizes look similar: each platform references its own resources.

The optional `tool/export-brand-icons.ps1` script uses Windows System.Drawing to export launcher sizes from `assets/brand/moneyflow-master.png`. Other platforms require their own build validation.

## Review records

The [September QA review](reviews/QA_REVIEW_2026-09-27.md) and [corresponding fixes](reviews/QA_FIXES_2026-09-27.md) preserve reproduction steps and migration decisions. Findings and test counts in those reports describe that date. Use [the release checklist](../RELEASE_SETUP.md) for outstanding publication work.

Physical-device upgrade, restart, picker recovery, TalkBack and release-performance checks remain necessary. Automated layout renders do not prove those interactions work on every device.

## Visual direction

Keep the existing five-tab structure and savings identity. Dark surfaces use charcoal (#0A0C10 / #14181C), with emerald (#10B981) for the balance and primary actions, rose (#FB7185) for negative activity and blue for transfers. Gold is a secondary accent; it must not replace the transfer meaning. Light mode uses its own readable green and neutral surfaces.

The current balance is the main visual focus. Use the existing sans-serif type scale and tabular figures for money, neutral goal/account surfaces, and unframed analytical breakdowns beneath the cash-flow summary. Avoid decorative charts, glow effects and automatic entrance animations. Reuse native button states and respect reduced-motion settings.

Semantic foreground/background pairs have automated contrast coverage in `test/theme_contrast_test.dart`. Date-picker overrides must retain the theme's matching `onPrimary` color. Check both themes and larger text whenever changing those tokens.

## Transaction ledger

Transactions opens to History; `?tab=add` opens Quick Add directly. Income and Expense actions select the existing entry form, while transfers remain available in that form. All, Daily, Week, Month and Year are calendar periods; weeks start on Monday. Detailed type, category, account and custom-date filters live under Filters. The summary follows every active filter and excludes transfers from income, expenses and net cash flow. It is not an account balance.

Rows are sorted newest first and grouped by local calendar date. In the ledger, a nonblank note is the title; category and account remain visible underneath. The original records, repository writes, balances and database schema are unchanged. `test/ledger_test.dart` covers calendar boundaries and filtered totals, including transfer exclusion.

## Editable design companion

The [MoneyFlow Figma study](https://www.figma.com/design/9ki9chexFSJE7LEJrGu9Bp) contains editable light/dark ledger layouts, reusable transaction rows and action buttons, and color variables. It uses synthetic records. The study describes visual hierarchy; Flutter remains the source of truth for native icons, scrolling, accessibility, input states and financial behavior.

The ledger emphasizes net cash flow, with income and expenses as supporting values. Date headings stay neutral. Rows show the category once unless a note is used as the title; amounts use tabular figures. Goal cards separate remaining money and target date. Date-filter controls use the same accessible chip pattern as the other filters.
