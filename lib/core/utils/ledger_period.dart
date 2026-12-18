/// Calendar ranges for the ledger; weeks start on Monday.
enum LedgerPeriod {
  all('All', 'All dates'),
  day('Daily', 'Today'),
  week('Week', 'This week, Monday to Sunday'),
  month('Month', 'This calendar month'),
  year('Year', 'This calendar year');

  final String label;
  final String hint;
  const LedgerPeriod(this.label, this.hint);

  bool contains(DateTime date, DateTime now) {
    if (this == all) return true;
    final local = date.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final start = switch (this) {
      day => today,
      week => DateTime(today.year, today.month, today.day - today.weekday + 1),
      month => DateTime(today.year, today.month),
      year => DateTime(today.year),
      all => today,
    };
    final end = switch (this) {
      day => DateTime(start.year, start.month, start.day + 1),
      week => DateTime(start.year, start.month, start.day + 7),
      month => DateTime(start.year, start.month + 1),
      year => DateTime(start.year + 1),
      all => today,
    };
    return !local.isBefore(start) && local.isBefore(end);
  }
}
