// The Standard and Scientific calculators: a list of tokens that the keys
// append to, and `=` to work it out. A port of calculator.js and
// scientific.js from the web app, with the same rules:
//
// * Typing a second operator replaces the first (`5 + ×` → `5 ×`).
// * Only a minus can start an expression, for a negative number.
// * One decimal point per number; a bare `.` becomes `0.`.
// * `N%` is N / 100.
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

  /// The expression so far, one token per key press (function results and
  /// constants are a single token).
  final List<String> tokens = [];

  /// The big number on the screen.
  String result = '0';

  /// Scientific only: angles in degrees (true) or radians (false).
  bool isDeg = true;

  /// Scientific only: the last result, used by a function key when no number
  /// has been typed since.
  double? lastResult;

  bool _isOperator(String token) => operators.contains(token);

  /// The digits of the number being typed (empty after an operator).
  String lastNumber() {
    final buffer = <String>[];
    for (var i = tokens.length - 1; i >= 0; i--) {
      if (_isOperator(tokens[i]) || tokens[i] == '**') break;
      buffer.insert(0, tokens[i]);
    }
    return buffer.join();
  }

  void addNumber(String digit) {
    if (digit == '.') {
      final last = lastNumber();
      if (last.contains('.')) return;
      if (last.isEmpty) tokens.add('0');
    }
    tokens.add(digit);
  }

  void addOperator(String op) {
    if (tokens.isEmpty) {
      if (op == '-') tokens.add(op);
      return;
    }
    final last = tokens.last;
    if (_isOperator(last) && last != '%') {
      tokens[tokens.length - 1] = op;
    } else {
      tokens.add(op);
    }
  }

  void clearAll() {
    tokens.clear();
    lastResult = null;
    result = '0';
  }

  void deleteLast() {
    if (tokens.isNotEmpty) tokens.removeLast();
  }

  /// Scientific xʸ: the next number typed becomes the exponent.
  void addPower() {
    if (tokens.isEmpty) return;
    if (!_isOperator(tokens.last)) tokens.add('**');
  }

  /// Scientific function keys work on the number being typed, or on the last
  /// result when nothing has been typed since `=`.
  void applyFunction(SciFunction fn) {
    if (fn == SciFunction.pi) {
      tokens.add(jsNumberToString(math.pi));
      return;
    }
    if (fn == SciFunction.e) {
      tokens.add(jsNumberToString(math.e));
      return;
    }

    final typed = lastNumber();
    final typedValue = double.tryParse(typed);
    if (typedValue == null && lastResult == null) return;
    final value = typedValue ?? lastResult!;

    // Replace the typed number with the function's result
    if (typedValue != null) {
      var chars = typed.length;
      while (chars > 0 && tokens.isNotEmpty) {
        chars -= tokens.removeLast().length;
      }
    }

    final toRad = isDeg ? math.pi / 180 : 1.0;
    final double out = switch (fn) {
      SciFunction.sin => math.sin(value * toRad),
      SciFunction.cos => math.cos(value * toRad),
      SciFunction.tan => math.tan(value * toRad),
      SciFunction.log => math.log(value) / math.ln10,
      SciFunction.ln => math.log(value),
      SciFunction.sqrt => math.sqrt(value),
      SciFunction.sq => value * value,
      SciFunction.inv => 1 / value,
      SciFunction.sign => -value,
      SciFunction.fact => factorial(value.isFinite ? value.round() : -1),
      SciFunction.pi || SciFunction.e => throw StateError('handled above'),
    };

    final rounded = roundTo10(out);
    tokens.add(jsNumberToString(rounded));
    lastResult = rounded;
  }

  static double factorial(int n) {
    if (n < 0) return double.nan;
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
    final expression = tokens.join();
    try {
      final value = evaluateExpression(expression);
      if (!value.isFinite) throw const ExpressionError('Not a finite number');
      final formatted = jsNumberToString(roundTo10(value));
      final entry = HistoryEntry(prettyExpression, formatted);
      result = formatted;
      lastResult = double.parse(formatted);
      tokens.clear();
      return entry;
    } on Object {
      result = 'Error';
      tokens.clear();
      return null;
    }
  }

  /// The expression line: `12*3**2` shows as `12×3^2`.
  String get prettyExpression => tokens.map(_pretty).join();

  static String _pretty(String token) => switch (token) {
    '*' => '×',
    '/' => '÷',
    '-' => '−',
    '**' => '^',
    _ => token.startsWith('-') ? '−${token.substring(1)}' : token,
  };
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
