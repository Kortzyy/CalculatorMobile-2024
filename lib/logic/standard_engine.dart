// The Standard and Scientific calculators: a list of tokens that the keys
// append to, and `=` to work it out. A port of keypad.js from the web app,
// with the same rules:
//
// * Typing a second operator replaces the first (`5 + ×` → `5 ×`).
// * On an empty expression an operator continues from the last result
//   (`5 + 3 =` then `+ 2 =` gives 10); without one, only a minus can start,
//   for a negative number.
// * One decimal point per number; a bare `.` becomes `0.`; no leading zeros.
// * `N%` is N / 100.
// * A number the calculator put in (a function's result, π, e, the last
//   result) is one token. A digit or a constant next to one multiplies
//   (`2 π` is 2 × π).
// * Results are rounded to 10 decimals to hide floating-point noise.

import 'dart:math' as math;

import 'expression.dart';
import 'format.dart';

/// One finished calculation, for History.
class HistoryEntry {
  const HistoryEntry(this.expression, this.result);
  final String expression;
  final String result;

  @override
  bool operator ==(Object other) => other is HistoryEntry && other.expression == expression && other.result == result;

  @override
  int get hashCode => Object.hash(expression, result);

  @override
  String toString() => '$expression = $result';
}

enum SciFunction { sin, cos, tan, log, ln, sqrt, sq, inv, sign, fact, pi, e }

class StandardEngine {
  static const operators = ['+', '-', '*', '/', '%'];

  /// The expression so far: one token per key press, and a number the
  /// calculator put in (a function's result, π, e, the last result) as a
  /// single token.
  final List<String> tokens = [];

  /// For each token, whether it is a number the calculator put in, so it is
  /// never mixed up with typed digits.
  final List<bool> _computed = [];

  /// The big number on the screen.
  String result = '0';

  /// Scientific only: angles in degrees (true) or radians (false).
  bool isDeg = true;

  /// The last result, at full precision, for the next key to continue from;
  /// null after C or an error.
  double? lastResult;

  bool _isOperator(String token) => operators.contains(token);

  bool _isComputed(int i) => i >= 0 && i < _computed.length && _computed[i];

  bool _isDigit(int i) => i >= 0 && i < tokens.length && !_computed[i] && RegExp(r'^[\d.]$').hasMatch(tokens[i]);

  /// A minus that makes the next number negative: at the start, or right after xʸ.
  bool _isUnaryMinus(int i) => i >= 0 && tokens[i] == '-' && (i == 0 || tokens[i - 1] == '**');

  void _add(String token, {bool computed = false}) {
    tokens.add(token);
    _computed.add(computed);
  }

  void _addValue(double value) => _add(jsNumberToString(value), computed: true);

  void _removeLast() {
    tokens.removeLast();
    _computed.removeLast();
  }

  void _clearTokens() {
    tokens.clear();
    _computed.clear();
  }

  /// The digits typed for the number at the end ("" after an operator or a
  /// computed number).
  String lastNumber() {
    final buffer = <String>[];
    for (var i = tokens.length - 1; _isDigit(i); i--) {
      buffer.insert(0, tokens[i]);
    }
    return buffer.join();
  }

  void addNumber(String digit) {
    if (_isComputed(tokens.length - 1)) _add('*'); // π then 2 is π × 2
    final typed = lastNumber();
    if (digit == '.') {
      if (typed.contains('.')) return;
      if (typed.isEmpty) _add('0');
    } else if (typed == '0') {
      _removeLast(); // 0 then 5 is 5, not 05
    }
    _add(digit);
  }

  void addOperator(String op) {
    if (tokens.isEmpty) {
      final last = lastResult;
      if (last != null) {
        _addValue(last);
      } else {
        if (op == '-') _add(op);
        return;
      }
    }
    final i = tokens.length - 1;
    final last = tokens[i];
    if (_isUnaryMinus(i)) {
      // Another operator cancels the minus: `−` then `×` at the start, or 2^− then × (2×)
      if (op != '-') {
        _removeLast();
        addOperator(op);
      }
      return;
    }
    if (last == '**') {
      // A minus after xʸ makes the exponent negative (2^−3); any other operator replaces xʸ
      if (op == '-') {
        _add(op);
      } else {
        tokens[i] = op;
      }
      return;
    }
    if (_isOperator(last) && last != '%' && !_computed[i]) {
      tokens[i] = op;
    } else {
      _add(op);
    }
  }

  void clearAll() {
    _clearTokens();
    lastResult = null;
    result = '0';
  }

  void deleteLast() {
    if (tokens.isNotEmpty) _removeLast();
  }

  void _error() {
    _clearTokens();
    lastResult = null;
    result = 'Error';
  }

  /// Scientific xʸ: the next number typed becomes the exponent.
  void addPower() {
    final last = lastResult;
    if (tokens.isEmpty && last != null) _addValue(last);
    final i = tokens.length - 1;
    if (i < 0 || tokens[i] == '**' || _isUnaryMinus(i)) return;
    if (_isOperator(tokens[i]) && tokens[i] != '%' && !_computed[i]) {
      tokens[i] = '**';
    } else {
      _add('**');
    }
  }

  /// Scientific function keys work on the number at the end, or on the last
  /// result when nothing has been typed since `=`.
  void applyFunction(SciFunction fn) {
    if (fn == SciFunction.pi || fn == SciFunction.e) {
      final i = tokens.length - 1;
      if (_isComputed(i) || _isDigit(i)) _add('*'); // 2 π is 2 × π
      _addValue(fn == SciFunction.pi ? math.pi : math.e);
      return;
    }

    // Take the number the function works on out of the expression
    final double value;
    final typed = lastNumber();
    if (_isComputed(tokens.length - 1)) {
      value = double.parse(tokens.last);
      _removeLast();
    } else if (typed.isNotEmpty) {
      for (var n = 0; n < typed.length; n++) {
        _removeLast(); // one token per typed character
      }
      value = double.parse(typed);
    } else if (tokens.isEmpty && lastResult != null) {
      value = lastResult!;
    } else {
      return; // nothing to work on yet, e.g. right after an operator
    }

    final toRad = isDeg ? math.pi / 180 : 1.0;
    final double out = switch (fn) {
      SciFunction.sin => math.sin(value * toRad),
      SciFunction.cos => math.cos(value * toRad),
      // tan 90°, 270°… is undefined; math.tan would give a huge number instead
      SciFunction.tan => isDeg && (value % 180).abs() == 90 ? double.nan : math.tan(value * toRad),
      SciFunction.log => math.log(value) / math.ln10,
      SciFunction.ln => math.log(value),
      SciFunction.sqrt => math.sqrt(value),
      SciFunction.sq => value * value,
      SciFunction.inv => 1 / value,
      SciFunction.sign => -value,
      SciFunction.fact => factorial(value),
      SciFunction.pi || SciFunction.e => throw StateError('handled above'),
    };

    if (!out.isFinite) {
      _error(); // √−1, log 0, tan 90°, 171!, 1/0…
      return;
    }
    final rounded = roundTo10(out);
    _addValue(rounded);
    lastResult = rounded;
  }

  /// n! for a whole number 0 or more; anything else has no factorial here.
  static double factorial(double n) {
    if (n.isNaN || n < 0 || n != n.roundToDouble()) return double.nan;
    var result = 1.0;
    for (var i = 2; i <= n && result.isFinite; i++) {
      result *= i;
    }
    return result;
  }

  /// Works out the expression. Returns the History entry, or null when there
  /// was nothing to work out or the result was an error.
  HistoryEntry? calculate() {
    if (tokens.isEmpty) return null;
    // A negative computed number keeps its sign as a whole: 3 − (−5), (−2)^2
    final source = [
      for (var i = 0; i < tokens.length; i++) _computed[i] && tokens[i].startsWith('-') ? '(${tokens[i]})' : tokens[i],
    ].join();
    try {
      final value = evaluateExpression(source);
      if (!value.isFinite) throw const ExpressionError('Not a finite number');
      final formatted = jsNumberToString(roundTo10(value));
      final entry = HistoryEntry(prettyExpression, formatted);
      result = formatted;
      lastResult = value; // full precision, so 1 ÷ 3 = × 3 = gives 1
      _clearTokens();
      return entry;
    } on Object {
      _error();
      return null;
    }
  }

  /// The expression line: `12*3**2` shows as `12×3^2`, a negative computed
  /// number in brackets inside a sum (`3−(−5)`), and computed numbers to 10
  /// decimals (`2×3.1415926536`).
  String get prettyExpression => [for (var i = 0; i < tokens.length; i++) _pretty(i)].join();

  String _pretty(int i) {
    final token = tokens[i];
    if (!_computed[i]) {
      return switch (token) {
        '*' => '×',
        '/' => '÷',
        '-' => '−',
        '**' => '^',
        _ => token,
      };
    }
    final value = double.parse(token);
    if (value >= 0) return jsNumberToString(roundTo10(value));
    final text = '−${jsNumberToString(roundTo10(-value))}';
    return i > 0 || (i + 1 < tokens.length && tokens[i + 1] == '**') ? '($text)' : text;
  }
}

/// The result's size step, from its length (the web app's `data-size`).
enum ResultSize { xl, l, m, s }

ResultSize resultSizeFor(String text) {
  final len = text.length;
  if (len > 18) return ResultSize.s;
  if (len > 13) return ResultSize.m;
  if (len > 10) return ResultSize.l;
  return ResultSize.xl;
}
