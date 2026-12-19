import '../../core/constants/categories.dart';
import '../database/database.dart';
import '../models/enums.dart';
import '../models/models.dart';

/// Exports transactions to RFC 4180 CSV with formula-injection neutralization
/// so users can safely open their records in Excel or Google Sheets.
class CsvExportService {
  final AppDatabase db;
  CsvExportService(this.db);

  Future<String> exportTransactionsCsv() async {
    final database = await db.database;
    final settingsRows = await database.query(
      'settings',
      columns: ['currency'],
      where: 'id = 1',
    );
    final currency = settingsRows.isNotEmpty
        ? settingsRows.first['currency'] as String? ?? 'PHP'
        : 'PHP';

    final customRows = await database.query(
      'custom_categories',
      columns: ['id', 'name'],
    );
    final categoryNames = <String, String>{
      for (final c in Categories.income) c.id: c.name,
      for (final c in Categories.expense) c.id: c.name,
      'transfer': 'Transfer',
      for (final row in customRows) row['id'] as String: row['name'] as String,
    };

    final txRows = await database.query(
      'transactions',
      orderBy: 'occurred_at DESC, id DESC',
    );

    final buf = StringBuffer()
      ..writeln('Date,Type,Category,Account,Destination Account,Amount,Currency,Notes');

    for (final row in txRows) {
      final tx = TxRecord.fromRow(row);
      final categoryLabel = categoryNames[tx.category] ?? tx.category;
      final dateStr = tx.occurredAt.toIso8601String();
      final typeLabel = switch (tx.type) {
        TxType.income => 'Income',
        TxType.expense => 'Expense',
        TxType.transfer => 'Transfer',
      };
      buf.writeln(
        [
          _escape(dateStr),
          _escape(typeLabel),
          _escape(categoryLabel),
          _escape(tx.account),
          _escape(tx.destinationAccount ?? ''),
          tx.amount.toStringAsFixed(2),
          _escape(currency),
          _escape(tx.notes ?? ''),
        ].join(','),
      );
    }
    return buf.toString();
  }

  static String _escape(String raw) {
    final trimmed = raw.trimLeft();
    final safe = trimmed.isNotEmpty &&
            const ['=', '+', '-', '@', '\t', '\r'].contains(trimmed[0])
        ? "'$raw"
        : raw;
    if (safe.contains(',') ||
        safe.contains('"') ||
        safe.contains('\n') ||
        safe.contains('\r')) {
      return '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }
}
