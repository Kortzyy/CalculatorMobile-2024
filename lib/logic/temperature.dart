// Temperature converter: Celsius, Fahrenheit and Kelvin. A port of
// temperature.js. Every conversion goes through Celsius.

import 'dart:math' as math;

import 'format.dart';
import 'standard_engine.dart' show HistoryEntry;

enum TempUnit {
  c('°C', 'Celsius', -273.15),
  f('°F', 'Fahrenheit', -459.67),
  k('K', 'Kelvin', 0);

  const TempUnit(this.symbol, this.label, this.zero);
  final String symbol;
  final String label;

  /// Absolute zero in this unit.
  final double zero;

  double toC(double v) => switch (this) {
    TempUnit.c => v,
    TempUnit.f => (v - 32) * 5 / 9,
    TempUnit.k => v - 273.15,
  };

  double fromC(double c) => switch (this) {
    TempUnit.c => c,
    TempUnit.f => c * 9 / 5 + 32,
    TempUnit.k => c + 273.15,
  };
}

class Temperature {
  static const maxValue = 1e12;
  static const decimals = 4;

  static const formulas = {
    'c>f': '°F = °C × 9/5 + 32',
    'f>c': '°C = (°F − 32) × 5/9',
    'c>k': 'K = °C + 273.15',
    'k>c': '°C = K − 273.15',
    'f>k': 'K = (°F − 32) × 5/9 + 273.15',
    'k>f': '°F = (K − 273.15) × 9/5 + 32',
  };

  /// A result a hair below absolute zero is floating-point noise: clamp it.
  static double convert(double value, TempUnit from, TempUnit to) {
    if (from == to) return value;
    return math.max(to.fromC(from.toC(value)), to.zero);
  }

  /// 1234.5 → "1,234.5"; -40 → "−40"; a value that rounds to zero is never "−0".
  static String formatNumber(double value, [int maxFraction = decimals]) {
    final text = formatMaxFraction(value, maxFraction);
    if (RegExp(r'^-0(\.0*)?$').hasMatch(text)) return text.substring(1);
    return text.replaceFirst(RegExp('^-'), '−');
  }

  /// 25 → "25 °C", with a no-break space.
  static String withUnit(double value, TempUnit unit, [int maxFraction = decimals]) =>
      '${formatNumber(value, maxFraction)} ${unit.symbol}';

  static String formula(TempUnit from, TempUnit to) =>
      from == to ? 'Same unit, no conversion' : formulas['${from.name}>${to.name}']!;

  /// Reads the temperature box: a value, or a hint or error to show under it.
  static ReadResult read(String raw, TempUnit from) {
    // Accept a typed or pasted minus sign (− or –) as well as "-"
    final text = raw.trim().replaceFirst(RegExp('^[−–]'), '-');
    if (text.isEmpty) return const ReadResult.hint('Enter a temperature to convert.');
    if (RegExp(r'^[-+]?\.?$').hasMatch(text)) return const ReadResult.hint('Finish typing the number.');
    // Allow thousands separators only in their proper places: -1,250.5
    final plain = RegExp(r'^[-+]?\d{1,3}(,\d{3})+(\.\d*)?$').hasMatch(text) ? text.replaceAll(',', '') : text;
    if (!RegExp(r'^[-+]?(\d+\.?\d*|\.\d+)$').hasMatch(plain)) {
      return const ReadResult.error('Enter a valid number, like 25, -40 or 98.6.');
    }
    final value = double.parse(plain);
    if (value < from.zero) {
      return ReadResult.error(
        "That's below absolute zero (${withUnit(from.zero, from)}), the lowest possible temperature.",
      );
    }
    if (value > maxValue) return ReadResult.error('Enter a temperature up to ${formatNumber(maxValue)}.');
    return ReadResult.value(value);
  }

  static HistoryEntry? historyEntry(String raw, TempUnit from, TempUnit to) {
    final read = Temperature.read(raw, from);
    final value = read.value;
    if (value == null) return null;
    return HistoryEntry(withUnit(value, from, 10), withUnit(convert(value, from, to), to));
  }
}

/// What a text box holds: a number, or a hint or an error about it.
class ReadResult {
  const ReadResult.value(double this.value) : hint = null, error = null;
  const ReadResult.hint(String this.hint) : value = null, error = null;
  const ReadResult.error(String this.error) : value = null, hint = null;

  final double? value;
  final String? hint;
  final String? error;

  String get message => error ?? hint ?? '';
  bool get isError => error != null;
}
