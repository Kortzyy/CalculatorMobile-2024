// BMI calculator. A port of bmi.js.
// BMI = weight (kg) ÷ height (m)². US heights and weights are turned into
// metres and kilograms first, so both unit systems share one formula.
// Categories: WHO, for adults aged 20 and older.

import 'format.dart';
import 'standard_engine.dart' show HistoryEntry;

const kgPerLb = 0.45359237;
const cmPerIn = 2.54;
const scaleMin = 15.0; // BMI at the left end of the scale bar
const scaleMax = 40.0; // BMI at the right end
const healthyMin = 18.5;
const healthyMax = 24.9;

enum UnitSystem { metric, us }

class Limits {
  const Limits(this.min, this.max, this.error);
  final double min;
  final double max;
  final String error;
}

class SystemInfo {
  const SystemInfo(this.formula, this.weightUnit, this.height, this.weight);
  final String formula;
  final String weightUnit;
  final Limits height;
  final Limits weight;
}

const systems = {
  UnitSystem.metric: SystemInfo(
    'BMI = kg ÷ m²',
    'kg',
    Limits(50, 280, 'Enter a height between 50 and 280 cm.'),
    Limits(2, 650, 'Enter a weight between 2 and 650 kg.'),
  ),
  UnitSystem.us: SystemInfo(
    'BMI = 703 × lb ÷ in²',
    'lb',
    Limits(20, 110, 'Enter a height between 1 ft 8 in and 9 ft 2 in.'),
    Limits(5, 1400, 'Enter a weight between 5 and 1,400 lb.'),
  ),
};

enum BmiCategory {
  under('Underweight', 18.5, 'Below 18.5'),
  healthy('Healthy weight', 25, '18.5 – 24.9'),
  over('Overweight', 30, '25 – 29.9'),
  obese('Obesity', double.infinity, '30 or more');

  const BmiCategory(this.label, this.below, this.range);
  final String label;
  final double below;
  final String range;

  static BmiCategory of(double bmi) => values.firstWhere((c) => bmi < c.below);

  /// "Obesity class II" for a BMI of 35 to 39.9, and so on (WHO obesity classes).
  String nameFor(double bmi) {
    if (this != obese) return label;
    return '$label class ${bmi < 35
        ? 'I'
        : bmi < 40
        ? 'II'
        : 'III'}';
  }
}

/// Which box a message is about.
enum BmiBox { cm, ft, inch, weight }

class _Number {
  const _Number({this.value, this.hint, this.error, this.empty = false});
  final double? value;
  final String? hint;
  final String? error;
  final bool empty;
}

class HeightRead {
  const HeightRead({this.cm, this.inches, this.text, this.hint, this.error, this.empty = false, this.bad = const []});
  final double? cm;
  final double? inches;
  final String? text;
  final String? hint;
  final String? error;
  final bool empty;
  final List<BmiBox> bad;
}

class WeightRead {
  const WeightRead({this.kg, this.text, this.hint, this.error, this.empty = false});
  final double? kg;
  final String? text;
  final String? hint;
  final String? error;
  final bool empty;
}

double round1(double value) => (value * 10).round() / 10;

String fmt1(double v) => formatMaxFraction(v, 1);
String fmt4(double v) => formatMaxFraction(v, 4);
String bmiText(double v) => formatFixed(v, 1);

/// The BMI form: what each box holds, and everything the screen shows.
class BmiModel {
  UnitSystem system = UnitSystem.metric;
  final Map<BmiBox, String> boxes = {for (final b in BmiBox.values) b: ''};

  /// Typed into since the last unit switch?
  bool edited = false;

  /// What each system's boxes held when the user switched away from it.
  final Map<UnitSystem, Map<BmiBox, String>> _typed = {};

  SystemInfo get info => systems[system]!;

  void setBox(BmiBox box, String text) {
    boxes[box] = text;
    edited = true;
  }

  static _Number _readNumber(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return const _Number(empty: true);
    if (text == '.') return const _Number(hint: 'Finish typing the number.');
    if (RegExp('^[-−–]').hasMatch(text)) return const _Number(error: 'Enter a positive number.');
    if (!RegExp(r'^(\d+\.?\d*|\.\d+)$').hasMatch(text)) {
      return const _Number(error: 'Enter a number, like 170 or 65.5.');
    }
    return _Number(value: double.parse(text));
  }

  HeightRead readHeight() {
    final limits = info.height;
    if (system == UnitSystem.metric) {
      final cm = _readNumber(boxes[BmiBox.cm]!);
      if (cm.value == null) {
        return HeightRead(hint: cm.hint, error: cm.error, empty: cm.empty, bad: const [BmiBox.cm]);
      }
      if (cm.value! < limits.min || cm.value! > limits.max) {
        return HeightRead(error: limits.error, bad: const [BmiBox.cm]);
      }
      return HeightRead(cm: cm.value, text: '${fmt4(cm.value!)} cm');
    }

    final ft = _readNumber(boxes[BmiBox.ft]!);
    final inch = _readNumber(boxes[BmiBox.inch]!);
    if (ft.empty && inch.empty) return const HeightRead(empty: true, bad: [BmiBox.ft, BmiBox.inch]);
    if (ft.error != null || ft.hint != null) {
      return HeightRead(hint: ft.hint, error: ft.error, bad: const [BmiBox.ft]);
    }
    if (inch.error != null || inch.hint != null) {
      return HeightRead(hint: inch.hint, error: inch.error, bad: const [BmiBox.inch]);
    }

    final feet = ft.value ?? 0;
    final inches = inch.value ?? 0;
    if (feet > 0 && inches >= 12) {
      return const HeightRead(error: 'Inches should be less than 12.', bad: [BmiBox.inch]);
    }
    final total = feet * 12 + inches;
    if (total < limits.min || total > limits.max) {
      return HeightRead(error: limits.error, bad: const [BmiBox.ft, BmiBox.inch]);
    }
    final text = feet == 0 ? '${fmt4(inches)} in' : '${fmt4(feet)} ft ${fmt4(inches)} in';
    return HeightRead(cm: total * cmPerIn, inches: total, text: text);
  }

  WeightRead readWeight() {
    final limits = info.weight;
    final w = _readNumber(boxes[BmiBox.weight]!);
    if (w.value == null) return WeightRead(hint: w.hint, error: w.error, empty: w.empty);
    if (w.value! < limits.min || w.value! > limits.max) return WeightRead(error: limits.error);
    return WeightRead(
      kg: system == UnitSystem.metric ? w.value : w.value! * kgPerLb,
      text: '${fmt4(w.value!)} ${info.weightUnit}',
    );
  }

  /// BMI to one decimal, the precision the WHO categories are defined at.
  static double computeBmi(double kg, double cm) {
    final m = cm / 100;
    return round1(kg / (m * m));
  }

  /// The weights that give a healthy BMI at this height, in the current unit.
  String healthyRange(double cm) {
    final m2 = (cm / 100) * (cm / 100);
    double toUnit(double kg) => system == UnitSystem.metric ? kg : kg / kgPerLb;
    return '${fmt1(toUnit(healthyMin * m2))} – ${fmt1(toUnit(healthyMax * m2))} ${info.weightUnit}';
  }

  /// The sum behind the number, e.g. "65 kg ÷ (1.7 m)² =".
  String operationText(HeightRead height, WeightRead weight) {
    if (system == UnitSystem.metric) {
      return '${weight.text} ÷ (${fmt4(height.cm! / 100)} m)² =';
    }
    return '703 × ${weight.text} ÷ (${fmt4(height.inches!)} in)² =';
  }

  BmiView view() {
    final height = readHeight();
    final weight = readWeight();
    final valid = height.cm != null && weight.kg != null;
    final bmi = valid ? computeBmi(weight.kg!, height.cm!) : null;
    final cat = bmi != null ? BmiCategory.of(bmi) : null;

    String? prompt;
    if (!valid) {
      final missing = [if (height.empty) 'height', if (weight.empty) 'weight'];
      prompt = missing.isEmpty ? '' : 'Enter your ${missing.join(' and ')} to see your BMI.';
    }

    return BmiView(
      height: height,
      weight: weight,
      bmi: bmi,
      category: cat,
      operation: valid ? operationText(height, weight) : '',
      result: bmi != null ? bmiText(bmi) : '—',
      categoryText: bmi != null ? cat!.nameFor(bmi) : prompt!,
      formula: info.formula,
      range: height.cm != null ? healthyRange(height.cm!) : '—',
      markerPosition: bmi == null ? null : (bmi.clamp(scaleMin, scaleMax) - scaleMin) / (scaleMax - scaleMin),
    );
  }

  HistoryEntry? historyEntry() {
    final height = readHeight();
    final weight = readWeight();
    if (height.cm == null || weight.kg == null) return null;
    final bmi = computeBmi(weight.kg!, height.cm!);
    return HistoryEntry('${height.text}, ${weight.text}', 'BMI ${bmiText(bmi)} (${BmiCategory.of(bmi).nameFor(bmi)})');
  }

  /// Copies the height and weight into the other unit system, so nothing has
  /// to be typed again. A box that can't be read is left empty.
  void switchSystem(UnitSystem next) {
    if (next == system) return;
    final height = readHeight();
    final weight = readWeight();
    _typed[system] = Map.of(boxes);

    final restore = _typed[next];
    if (!edited && restore != null) {
      // Switching straight back: restore exactly what was typed, without rounding twice
      boxes.addAll(restore);
    } else if (next == UnitSystem.us) {
      if (height.cm != null) {
        final totalIn = round1(height.cm! / cmPerIn);
        final feet = (totalIn / 12).floorToDouble();
        boxes[BmiBox.ft] = jsNumberToString(feet);
        boxes[BmiBox.inch] = jsNumberToString(round1(totalIn - feet * 12));
      } else {
        boxes[BmiBox.ft] = '';
        boxes[BmiBox.inch] = '';
      }
      boxes[BmiBox.weight] = weight.kg != null ? jsNumberToString(round1(weight.kg! / kgPerLb)) : '';
    } else {
      boxes[BmiBox.cm] = height.cm != null ? jsNumberToString(round1(height.cm!)) : '';
      boxes[BmiBox.weight] = weight.kg != null ? jsNumberToString(round1(weight.kg!)) : '';
    }

    system = next;
    edited = false;
  }
}

class BmiView {
  const BmiView({
    required this.height,
    required this.weight,
    required this.bmi,
    required this.category,
    required this.operation,
    required this.result,
    required this.categoryText,
    required this.formula,
    required this.range,
    required this.markerPosition,
  });

  final HeightRead height;
  final WeightRead weight;
  final double? bmi;
  final BmiCategory? category;
  final String operation;
  final String result;
  final String categoryText;
  final String formula;
  final String range;

  /// 0–1 along the scale bar, or null when there is no BMI.
  final double? markerPosition;
}
