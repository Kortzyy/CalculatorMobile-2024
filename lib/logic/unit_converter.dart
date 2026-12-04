// Speed and Time converters. A port of converter.js, speed.js and time.js.
// Every unit has its size in one base unit (m/s for speed, seconds for
// time), so any pair converts as: value × from.size ÷ to.size.

import 'format.dart';
import 'standard_engine.dart' show HistoryEntry;
import 'temperature.dart' show ReadResult;

class Unit {
  const Unit(this.id, this.symbol, this.name, this.size, {this.prefix = false});
  final String id;
  final String symbol;
  final String name;

  /// Size in the base unit.
  final double size;

  /// Write the symbol first, as in "Mach 2".
  final bool prefix;
}

class UnitSet {
  const UnitSet({
    required this.units,
    required this.from,
    required this.to,
    required this.noun,
    required this.example,
    required this.initialValue,
    required this.intro,
    required this.note,
  });

  final List<Unit> units;
  final String from;
  final String to;

  /// What is converted, for messages ("speed", "duration").
  final String noun;

  /// Example numbers for the error message ("100 or 62.5").
  final String example;
  final String initialValue;
  final String intro;
  final String note;

  Unit unit(String id) => units.firstWhere((u) => u.id == id);
}

const _day = 86400.0;
const _year = 365.2425 * _day; // average Gregorian year: 97 leap days every 400 years

const speedUnits = UnitSet(
  units: [
    Unit('mps', 'm/s', 'Meters per second', 1),
    Unit('kph', 'km/h', 'Kilometers per hour', 1000 / 3600),
    Unit('mph', 'mph', 'Miles per hour', 0.44704), // 1,609.344 m per hour
    Unit('fps', 'ft/s', 'Feet per second', 0.3048),
    Unit('knot', 'kn', 'Knots', 1852 / 3600), // 1 nautical mile (1,852 m) per hour
    Unit('mach', 'Mach', 'Mach', 340.29, prefix: true), // speed of sound at sea level, 15 °C
  ],
  from: 'kph',
  to: 'mph',
  noun: 'speed',
  example: '100 or 62.5',
  initialValue: '100',
  intro:
      'Convert speeds between meters per second, kilometers per hour, miles per hour, feet per second, knots and Mach.',
  note: '1 knot is 1 nautical mile (1,852 m) per hour. Mach 1 is taken as 340.29 m/s, the speed of sound at sea level at 15 °C; it is lower in colder air and at altitude.',
);

const timeUnits = UnitSet(
  units: [
    Unit('us', 'µs', 'Microseconds', 1e-6),
    Unit('ms', 'ms', 'Milliseconds', 1e-3),
    Unit('s', 's', 'Seconds', 1),
    Unit('min', 'min', 'Minutes', 60),
    Unit('h', 'h', 'Hours', 3600),
    Unit('d', 'd', 'Days', _day),
    Unit('wk', 'wk', 'Weeks', 7 * _day),
    Unit('mo', 'mo', 'Months', _year / 12),
    Unit('yr', 'yr', 'Years', _year),
  ],
  from: 'min',
  to: 'h',
  noun: 'duration',
  example: '90 or 1.5',
  initialValue: '90',
  intro: 'Convert durations between microseconds, seconds, minutes, hours, days, weeks, months and years.',
  note: 'Months and years are calendar averages: 1 year is 365.2425 days (the Gregorian calendar, with its leap years) and 1 month is a twelfth of that, 30.436875 days.',
);

class UnitConverter {
  static const maxValue = 1e15;

  /// 1234.5 → "1,234.5"; 0.0000123 → "0.0000123"; 3.2e-11 → "3.2 × 10⁻¹¹".
  static String formatNumber(double raw) {
    final value = roundToPrecision12(raw); // drop noise, e.g. 1.6093440000000001
    final abs = value.abs();
    if (abs != 0 && (abs < 1e-6 || abs >= maxValue)) {
      final parts = value.toStringAsExponential(6).split('e');
      final mantissa = jsNumberToString(double.parse(parts[0]));
      return '$mantissa × 10${superscript(int.parse(parts[1]))}';
    }
    return abs >= 1 ? formatMaxFraction(value, 6) : formatMaxSignificant(value, 7);
  }

  /// "100 km/h"; Mach goes first: "Mach 2". The no-break space keeps them together.
  static String withUnit(String text, Unit unit) => unit.prefix ? '${unit.symbol} $text' : '$text ${unit.symbol}';

  static double convert(double value, Unit a, Unit b) =>
      identical(a, b) || a.id == b.id ? value : value * a.size / b.size;

  static ReadResult read(String raw, UnitSet set) {
    final text = raw.trim();
    if (text.isEmpty) return ReadResult.hint('Enter a ${set.noun} to convert.');
    if (RegExp(r'^[-+]?\.?$').hasMatch(text)) return const ReadResult.hint('Finish typing the number.');
    if (RegExp('^[-−–]').hasMatch(text)) return ReadResult.error('Enter a ${set.noun} of 0 or more.');
    // Allow thousands separators only in their proper places: 1,250.5
    final plain = RegExp(r'^\+?\d{1,3}(,\d{3})+(\.\d*)?$').hasMatch(text) ? text.replaceAll(',', '') : text;
    if (!RegExp(r'^\+?(\d+\.?\d*|\.\d+)$').hasMatch(plain)) {
      return ReadResult.error('Enter a valid number, like ${set.example}.');
    }
    final value = double.parse(plain);
    if (value > maxValue) {
      return ReadResult.error('Enter a ${set.noun} up to ${formatMaxFraction(maxValue, 6)}.');
    }
    return ReadResult.value(value);
  }

  /// "km/h = mph × 1.609344", or "÷" when the factor is below 1: "m/s = km/h ÷ 3.6".
  static String formula(Unit from, Unit to) {
    if (from.id == to.id) return 'Same unit, no conversion';
    final ratio = from.size / to.size;
    return ratio >= 1
        ? '${to.symbol} = ${from.symbol} × ${formatNumber(ratio)}'
        : '${to.symbol} = ${from.symbol} ÷ ${formatNumber(1 / ratio)}';
  }

  static String inputText(double value, Unit unit) => withUnit(formatMaxSignificant(value, 15), unit);

  static String resultText(double value, Unit from, Unit to) => withUnit(formatNumber(convert(value, from, to)), to);

  static HistoryEntry? historyEntry(String raw, UnitSet set, Unit from, Unit to) {
    final value = read(raw, set).value;
    if (value == null) return null;
    return HistoryEntry(inputText(value, from), resultText(value, from, to));
  }
}
