import 'money_amount.dart';

/// Lightweight arithmetic evaluator for Quick Add amount inputs like
/// `185 + 65` or `450 / 2`, keeping users from leaving the app to calculate.
class AmountExpression {
  AmountExpression._();

  static const double maxAmount = 999999999.99;
  static final RegExp _operatorPattern = RegExp(r'[+\-*/×÷−]');

  static bool hasOperator(String raw) => _operatorPattern.hasMatch(raw);

  static String _normalize(String raw) => raw
      .replaceAll('×', '*')
      .replaceAll('÷', '/')
      .replaceAll('−', '-')
      .replaceAll(',', '')
      .replaceAll(' ', '');

  /// Evaluates [raw] using standard operator precedence (`*`/`/` before `+`/`-`).
  /// Returns `null` for invalid syntax, division by zero, non-finite values,
  /// values `<= 0`, or values above [maxAmount].
  static double? evaluate(String raw) {
    final s = _normalize(raw.trim());
    if (s.isEmpty) return null;

    final parser = _Parser(s);
    final value = parser.parseExpression();
    if (value == null || !parser.isAtEnd || !value.isFinite) return null;

    final rounded = MoneyAmount.round(value);
    if (!rounded.isFinite || rounded <= 0 || rounded > maxAmount) return null;
    return rounded;
  }
}

class _Parser {
  final String _s;
  int _pos = 0;

  _Parser(this._s);

  bool get isAtEnd => _pos >= _s.length;

  double? parseExpression() {
    var left = _parseTerm();
    if (left == null) return null;
    var acc = left;
    while (!isAtEnd) {
      final op = _s[_pos];
      if (op != '+' && op != '-') break;
      _pos++;
      final right = _parseTerm();
      if (right == null) return null;
      acc = op == '+' ? acc + right : acc - right;
    }
    return acc;
  }

  double? _parseTerm() {
    var left = _parseNumber();
    if (left == null) return null;
    var acc = left;
    while (!isAtEnd) {
      final op = _s[_pos];
      if (op != '*' && op != '/') break;
      _pos++;
      final right = _parseNumber();
      if (right == null) return null;
      if (op == '/') {
        if (right == 0) return null;
        acc = acc / right;
      } else {
        acc = acc * right;
      }
    }
    return acc;
  }

  double? _parseNumber() {
    final start = _pos;
    var hasDot = false;
    while (!isAtEnd) {
      final ch = _s.codeUnitAt(_pos);
      if (ch >= 0x30 && ch <= 0x39) {
        _pos++;
      } else if (ch == 0x2e && !hasDot) {
        hasDot = true;
        _pos++;
      } else {
        break;
      }
    }
    if (_pos == start) return null;
    final token = _s.substring(start, _pos);
    if (token == '.') return null;
    return double.tryParse(token);
  }
}
