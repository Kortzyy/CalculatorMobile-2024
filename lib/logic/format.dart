// Number formatting that matches what the web app shows.
//
// The web app formats with JavaScript (`String(n)`, `toFixed`, and
// `Intl.NumberFormat("en-US", ...)`). These helpers give the same text in
// Dart, so a calculation shows the same result on the phone as in the browser.

/// Formats a number the way JavaScript's `String(number)` does:
/// `100.0` → `"100"`, `0.1` → `"0.1"`, `1e21` → `"1e+21"`, `-0.0` → `"0"`.
String jsNumberToString(double value) {
  if (value.isNaN) return 'NaN';
  if (value.isInfinite) return value > 0 ? 'Infinity' : '-Infinity';
  if (value == 0) return '0';
  final text = value.toString();
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

/// `parseFloat(value.toFixed(10))`: drops floating-point noise such as
/// `0.30000000000000004`.
double roundTo10(double value) {
  if (!value.isFinite) return value;
  return double.parse(value.toStringAsFixed(10));
}

/// `Number(value.toPrecision(12))`.
double roundToPrecision12(double value) {
  if (!value.isFinite || value == 0) return value;
  return double.parse(value.toStringAsPrecision(12));
}

/// Turns `"1.5e-7"` or `"1.2e+21"` into plain digits (`"0.00000015"`,
/// `"1200000000000000000000"`). Plain input is returned unchanged.
/// The input has no sign.
String _plainDecimal(String text) {
  final e = text.indexOf(RegExp('[eE]'));
  if (e < 0) return text;
  final mantissa = text.substring(0, e);
  final exponent = int.parse(text.substring(e + 1));
  final dot = mantissa.indexOf('.');
  final digits = mantissa.replaceAll('.', '');
  // Position of the decimal point within `digits`, after the shift.
  final point = (dot < 0 ? mantissa.length : dot) + exponent;
  if (point <= 0) return '0.${'0' * -point}$digits';
  if (point >= digits.length) return digits + '0' * (point - digits.length);
  return '${digits.substring(0, point)}.${digits.substring(point)}';
}

/// `"1234567.5"` → `"1,234,567.5"`.
String _group(String plain) {
  final dot = plain.indexOf('.');
  final whole = dot < 0 ? plain : plain.substring(0, dot);
  final fraction = dot < 0 ? '' : plain.substring(dot);
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
    buffer.write(whole[i]);
  }
  return '$buffer$fraction';
}

String _sign(double value) => value.isNegative ? '-' : '';

// `Intl.NumberFormat` rounds the number's shortest decimal form (what
// `String(n)` shows), half away from zero: 2.1740625 → "2.174063" at 6
// decimals, where `toFixed` would round the binary value down. These helpers
// do the same, on a list of digits and the position of the decimal point.

/// The shortest decimal form of [abs] (not negative): its digits without
/// leading zeros, and how many of them come before the decimal point
/// (0.05 → ("5", -1); 120 → ("12", 3)).
(String, int) _decimal(double abs) {
  final plain = _plainDecimal(abs.toString());
  final dot = plain.indexOf('.');
  var digits = dot < 0 ? plain : plain.replaceFirst('.', '');
  var point = dot < 0 ? plain.length : dot;
  var start = 0;
  while (start < digits.length - 1 && digits[start] == '0') {
    start++;
  }
  digits = digits.substring(start);
  point -= start;
  digits = digits.replaceFirst(RegExp(r'0+$'), '');
  return digits.isEmpty ? ('', 1) : (digits, point);
}

/// Keeps the first [keep] digits, rounding half away from zero.
(String, int) _roundDigits(String digits, int point, int keep) {
  if (keep >= digits.length) return (digits, point);
  if (keep < 0) return ('', 1);
  final up = digits.codeUnitAt(keep) >= 0x35; // '5'
  var kept = digits.substring(0, keep).split('');
  if (up) {
    var i = kept.length - 1;
    while (i >= 0 && kept[i] == '9') {
      kept[i] = '0';
      i--;
    }
    if (i >= 0) {
      kept[i] = String.fromCharCode(kept[i].codeUnitAt(0) + 1);
    } else {
      kept = ['1', ...kept];
      point++;
    }
  }
  final text = kept.join().replaceFirst(RegExp(r'0+$'), '');
  return text.isEmpty ? ('', 1) : (text, point);
}

/// Plain text for digits and a point, with at least [minFraction] decimals.
String _render(String digits, int point, [int minFraction = 0]) {
  String whole, fraction;
  if (digits.isEmpty) {
    whole = '0';
    fraction = '';
  } else if (point <= 0) {
    whole = '0';
    fraction = '0' * -point + digits;
  } else if (point >= digits.length) {
    whole = digits + '0' * (point - digits.length);
    fraction = '';
  } else {
    whole = digits.substring(0, point);
    fraction = digits.substring(point);
  }
  if (fraction.length < minFraction) fraction += '0' * (minFraction - fraction.length);
  return fraction.isEmpty ? whole : '$whole.$fraction';
}

String _intl(double value, String Function(String digits, int point) build) {
  if (value.isNaN) return 'NaN';
  if (value.isInfinite) return value > 0 ? '∞' : '-∞';
  final (digits, point) = _decimal(value.abs());
  return _sign(value) + _group(build(digits, point));
}

/// `Intl.NumberFormat("en-US", { maximumFractionDigits: n })`.
String formatMaxFraction(double value, int maxFraction) => _intl(value, (digits, point) {
  final (d, p) = _roundDigits(digits, point, point + maxFraction);
  return _render(d, p);
});

/// `Intl.NumberFormat("en-US", { minimumFractionDigits: n, maximumFractionDigits: n })`.
String formatFixed(double value, int fraction) => _intl(value, (digits, point) {
  final (d, p) = _roundDigits(digits, point, point + fraction);
  return _render(d, p, fraction);
});

/// `Intl.NumberFormat("en-US", { maximumSignificantDigits: n })`.
String formatMaxSignificant(double value, int maxSignificant) => _intl(value, (digits, point) {
  final (d, p) = _roundDigits(digits, point, maxSignificant);
  return _render(d, p);
});

const _superscript = {
  '-': '⁻',
  '0': '⁰',
  '1': '¹',
  '2': '²',
  '3': '³',
  '4': '⁴',
  '5': '⁵',
  '6': '⁶',
  '7': '⁷',
  '8': '⁸',
  '9': '⁹',
};

/// `-11` → `"⁻¹¹"`.
String superscript(int number) => number.toString().split('').map((c) => _superscript[c] ?? c).join();
