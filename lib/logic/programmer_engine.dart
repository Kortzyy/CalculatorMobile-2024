// The Programmer calculator: whole numbers in HEX, DEC, OCT or BIN, at
// 8, 16, 32 or 64 bits, signed (two's complement). A port of programmer.js.
//
// Operators follow JavaScript's precedence, as the web app's `eval` did:
// × ÷, then + −, then << >>, then AND, then XOR, then OR. Division rounds
// toward zero. The result wraps to the bit width.

import 'standard_engine.dart' show HistoryEntry;

enum NumberBase {
  hex('HEX', 16),
  dec('DEC', 10),
  oct('OCT', 8),
  bin('BIN', 2);

  const NumberBase(this.label, this.radix);
  final String label;
  final int radix;
}

class ProgrammerEngine {
  static const bitWidths = [8, 16, 32, 64];

  /// Operator tokens and how they show on screen.
  static const symbols = {
    '&': 'AND',
    '|': 'OR',
    '^': 'XOR',
    '<<': '<<',
    '>>': '>>',
    '*': '×',
    '/': '÷',
    '+': '+',
    '-': '−',
  };

  NumberBase base = NumberBase.dec;
  int width = 32;

  /// e.g. `["FF", "+", "1"]`: numbers are whole strings in the current base.
  final List<String> tokens = [];

  /// The result of the last `=`.
  BigInt lastValue = BigInt.zero;
  bool hasError = false;

  static bool isOp(String token) => symbols.containsKey(token);
  static String show(String token) => isOp(token) ? symbols[token]! : token.toUpperCase();

  BigInt wrap(BigInt value) => value.toSigned(width);

  BigInt parse(String text, [NumberBase? from]) => BigInt.parse(text, radix: (from ?? base).radix);

  String format(BigInt value, [NumberBase? to]) {
    final b = to ?? base;
    final shown = b == NumberBase.dec ? value : value.toUnsigned(width);
    return shown.toRadixString(b.radix).toUpperCase();
  }

  /// `"11111111"` → `"1111 1111"`, for the HEX and BIN readouts.
  static String group(String text) {
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 4 == 0) buffer.write(' ');
      buffer.write(text[i]);
    }
    return buffer.toString();
  }

  bool get lastIsNumber => tokens.isNotEmpty && !isOp(tokens.last);

  /// The value the readouts show: the number being typed, or the last result.
  BigInt get current {
    for (var i = tokens.length - 1; i >= 0; i--) {
      if (!isOp(tokens[i])) return wrap(parse(tokens[i]));
    }
    return lastValue;
  }

  /// Whether a digit key can be used in the current base.
  bool digitEnabled(String digit) => int.parse(digit, radix: 16) < base.radix;

  // ── Input ──

  /// Whether a value can be typed at the current bit width (signed in DEC,
  /// all bits in HEX, OCT and BIN).
  bool fits(BigInt value) => (base == NumberBase.dec ? value.toSigned(width) : value.toUnsigned(width)) == value;

  void addDigit(String digit) {
    hasError = false;
    if (!digitEnabled(digit)) return;
    // No leading zeros, and a digit that would overflow the bit width is ignored
    final text = lastIsNumber && tokens.last != '0' ? tokens.last + digit : digit;
    if (!fits(parse(text))) return;
    if (lastIsNumber) {
      tokens[tokens.length - 1] = text;
    } else {
      tokens.add(text);
    }
  }

  void addOp(String op) {
    hasError = false;
    if (tokens.isEmpty) tokens.add(format(lastValue));
    if (isOp(tokens.last)) {
      tokens[tokens.length - 1] = op;
    } else {
      tokens.add(op);
    }
  }

  void backspace() {
    hasError = false;
    if (tokens.isEmpty) return;
    final last = tokens.last;
    final next = last.substring(0, last.length - 1);
    if (isOp(last) || next.isEmpty || next == '-') {
      tokens.removeLast();
    } else {
      tokens[tokens.length - 1] = next;
    }
  }

  void clear() {
    hasError = false;
    tokens.clear();
    lastValue = BigInt.zero;
  }

  void not() {
    hasError = false;
    _setValue(wrap(~current));
  }

  void _setValue(BigInt value) {
    if (lastIsNumber) {
      tokens[tokens.length - 1] = format(value);
    } else {
      tokens.add(format(value));
    }
  }

  HistoryEntry? calculate() {
    hasError = false;
    if (tokens.isEmpty) return null;
    if (isOp(tokens.last)) tokens.removeLast();
    HistoryEntry? entry;
    try {
      final values = [for (final t in tokens) isOp(t) ? t : wrap(parse(t))];
      final out = wrap(_evaluate(values));
      entry = HistoryEntry('${tokens.map(show).join(' ')} (${base.label})', format(out));
      lastValue = out;
    } on Object {
      hasError = true;
      lastValue = BigInt.zero;
    }
    tokens.clear();
    return entry;
  }

  // ── Modes ──

  void setBase(NumberBase next) {
    final previous = base;
    base = next;
    _reformat(previous);
  }

  void setWidth(int next) {
    width = next;
    _reformat(base);
  }

  void _reformat(NumberBase previous) {
    lastValue = wrap(lastValue);
    for (var i = 0; i < tokens.length; i++) {
      if (!isOp(tokens[i])) tokens[i] = format(wrap(parse(tokens[i], previous)));
    }
  }

  // ── Display ──

  String get operationText => tokens.map(show).join(' ');

  String get resultText {
    if (hasError) return 'Error';
    if (lastIsNumber) return tokens.last.toUpperCase();
    return format(current);
  }

  /// The value in one base, grouped by 4 for HEX and BIN.
  String readout(NumberBase b) {
    final text = format(current, b);
    return b == NumberBase.hex || b == NumberBase.bin ? group(text) : text;
  }

  // ── Evaluation with JavaScript precedence ──

  static const _precedence = {'*': 5, '/': 5, '+': 4, '-': 4, '<<': 3, '>>': 3, '&': 2, '^': 1, '|': 0};

  /// Largest shift accepted, so a typo like `1 << 9999999999` can't freeze
  /// the app (JavaScript throws a RangeError for these too).
  static const _maxShift = 1 << 20;

  static BigInt _evaluate(List<Object> items) {
    final values = <BigInt>[];
    final ops = <String>[];

    void reduce() {
      final op = ops.removeLast();
      final b = values.removeLast();
      final a = values.removeLast();
      values.add(_apply(a, op, b));
    }

    for (final item in items) {
      if (item is BigInt) {
        values.add(item);
      } else {
        final op = item as String;
        while (ops.isNotEmpty && _precedence[ops.last]! >= _precedence[op]!) {
          reduce();
        }
        ops.add(op);
      }
    }
    while (ops.isNotEmpty) {
      reduce();
    }
    if (values.length != 1) throw const FormatException('Bad expression');
    return values.single;
  }

  static BigInt _apply(BigInt a, String op, BigInt b) {
    switch (op) {
      case '+':
        return a + b;
      case '-':
        return a - b;
      case '*':
        return a * b;
      case '/':
        if (b == BigInt.zero) throw const FormatException('Division by zero');
        return a ~/ b;
      case '&':
        return a & b;
      case '|':
        return a | b;
      case '^':
        return a ^ b;
      case '<<':
        return _shiftLeft(a, b);
      case '>>':
        return _shiftLeft(a, -b);
    }
    throw FormatException('Unknown operator $op');
  }

  static BigInt _shiftLeft(BigInt a, BigInt by) {
    if (by.abs() > BigInt.from(_maxShift)) {
      if (by.isNegative) return a.isNegative ? BigInt.from(-1) : BigInt.zero;
      if (a == BigInt.zero) return a;
      throw const FormatException('Shift too large');
    }
    final n = by.toInt();
    return n >= 0 ? a << n : a >> -n;
  }
}
