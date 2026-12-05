// Evaluates the expressions built by the Standard and Scientific calculators,
// with the same grammar as `evaluate()` in the web app's keypad.js:
//
//   expression := term (('+' | '-') term)*
//   term       := unary (('*' | '/') unary)*
//   unary      := ('-' | '+') unary | power
//   power      := percent ('**' unary)?      (right-associative)
//   percent    := primary '%'?               (N% is N / 100)
//   primary    := number | '(' expression ')'
//
// Brackets only come from the calculator itself, around a negative computed
// number: `3-(-5)`, `(-2)**2`. Numbers may be written as `12`, `12.`, `.5`,
// `1.5e-7`, `Infinity` or `NaN`, which is how JavaScript prints the results
// that the calculators put back into an expression.

import 'dart:math' as math;

class ExpressionError implements Exception {
  const ExpressionError(this.message);
  final String message;

  @override
  String toString() => 'ExpressionError: $message';
}

double evaluateExpression(String source) => _Parser(source).parse();

class _Parser {
  _Parser(this.source);

  final String source;
  int pos = 0;

  static final _number = RegExp(r'(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?|Infinity|NaN');

  double parse() {
    if (source.isEmpty) throw const ExpressionError('Empty expression');
    final value = _expression();
    if (pos != source.length) {
      throw ExpressionError('Unexpected "${source[pos]}" at $pos');
    }
    return value;
  }

  bool _eat(String text) {
    if (source.startsWith(text, pos)) {
      pos += text.length;
      return true;
    }
    return false;
  }

  bool _peek(String text) => source.startsWith(text, pos);

  double _expression() {
    var value = _term();
    while (true) {
      if (_eat('+')) {
        value += _term();
      } else if (_eat('-')) {
        value -= _term();
      } else {
        return value;
      }
    }
  }

  double _term() {
    var value = _unary();
    while (true) {
      if (_peek('**')) return value;
      if (_eat('*')) {
        value *= _unary();
      } else if (_eat('/')) {
        value /= _unary();
      } else {
        return value;
      }
    }
  }

  double _unary() {
    if (_eat('-')) return -_unary();
    if (_eat('+')) return _unary();
    return _power();
  }

  double _power() {
    final base = _percent();
    if (_eat('**')) return _pow(base, _unary());
    return base;
  }

  double _percent() {
    final value = _primary();
    return _eat('%') ? value / 100 : value;
  }

  double _primary() {
    if (_eat('(')) {
      final value = _expression();
      if (!_eat(')')) throw ExpressionError('Missing ")" at $pos');
      return value;
    }
    return _numberLiteral();
  }

  double _numberLiteral() {
    final match = _number.matchAsPrefix(source, pos);
    if (match == null) {
      throw ExpressionError(pos < source.length ? 'Unexpected "${source[pos]}" at $pos' : 'Unexpected end');
    }
    pos = match.end;
    return double.parse(match[0]!);
  }

  /// JavaScript's `**`, which returns NaN for 1 ** ±Infinity where Dart's
  /// `pow` returns 1. Everything else agrees.
  static double _pow(double base, double exponent) {
    if (exponent.isInfinite && base.abs() == 1) return double.nan;
    return math.pow(base, exponent).toDouble();
  }
}
