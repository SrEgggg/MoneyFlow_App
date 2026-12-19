import 'dart:developer' as dev;

/// Simple application-wide logger with a bounded in-memory ring buffer so
/// users can inspect or share error diagnostics without cloud tracking.
class AppLogger {
  static const int maxEntries = 100;
  static final List<String> _buffer = <String>[];

  final String tag;

  AppLogger([this.tag = 'App']);

  static List<String> recentEntries() => List.unmodifiable(_buffer);

  static String exportText() =>
      _buffer.isEmpty ? 'No diagnostic entries recorded in this session.' : _buffer.join('\n');

  static void clear() => _buffer.clear();

  void info(String message, {Object? error, StackTrace? stack}) {
    _log('INFO', message, error, stack);
  }

  void warn(String message, {Object? error, StackTrace? stack}) {
    _log('WARN', message, error, stack);
  }

  void error(String message, {Object? error, StackTrace? stack}) {
    _log('ERROR', message, error, stack);
  }

  void _log(String level, String message, Object? error, StackTrace? stack) {
    final timestamp = DateTime.now().toIso8601String();
    final suffix = error != null ? ' (${error.runtimeType})' : '';
    final logLine = '[$timestamp] [$tag] $level: $message$suffix';

    if (_buffer.length >= maxEntries) {
      _buffer.removeAt(0);
    }
    _buffer.add(logLine);

    switch (level) {
      case 'INFO':
        dev.log(logLine, name: tag);
        break;
      case 'WARN':
        dev.log(logLine, name: tag, level: 900);
        break;
      case 'ERROR':
        dev.log(
          logLine,
          name: tag,
          level: 1000,
          error: error,
          stackTrace: stack,
        );
        break;
    }
  }
}
