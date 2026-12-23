// Unit tests for the calculator logic: number formatting, the expression
// parser, and the cases where the app fixes a bug in the web app.

import 'package:calculator_mobile/logic/bmi.dart';
import 'package:calculator_mobile/logic/expression.dart';
import 'package:calculator_mobile/logic/format.dart';
import 'package:calculator_mobile/logic/history_entry.dart';
import 'package:calculator_mobile/logic/programmer_engine.dart';
import 'package:calculator_mobile/logic/standard_engine.dart';
import 'package:calculator_mobile/logic/temperature.dart';
import 'package:calculator_mobile/logic/unit_converter.dart';
import 'package:flutter_test/flutter_test.dart';

/// Presses keys on a Standard/Scientific engine: digits, operators, `=`,
/// and Scientific function names (sin, sq, pi, ...).
StandardEngine press(String keys, {bool deg = true}) {
  final engine = StandardEngine()..isDeg = deg;
  for (final k in keys.split(' ')) {
    if (RegExp(r'^[0-9.]+$').hasMatch(k)) {
      for (final c in k.split('')) {
        engine.addNumber(c);
      }
    } else if (StandardEngine.operators.contains(k)) {
      engine.addOperator(k);
    } else if (k == '=') {
      engine.calculate();
    } else if (k == 'pow') {
      engine.addPower();
    } else {
      engine.applyFunction(SciFunction.values.byName(k));
    }
  }
  return engine;
}

void main() {
  group('Number formatting like JavaScript', () {
    test('String(number)', () {
      expect(jsNumberToString(100), '100');
      expect(jsNumberToString(0.1), '0.1');
      expect(jsNumberToString(-0.0), '0');
      expect(jsNumberToString(1e21), '1e+21');
      expect(jsNumberToString(1e-7), '1e-7');
      expect(jsNumberToString(double.infinity), 'Infinity');
    });

    test('Intl rounds the shortest decimal, half away from zero', () {
      // toFixed would give 1.00 here: the binary value is just under 1.005
      expect(formatMaxFraction(1.005, 2), '1.01');
      expect(formatMaxFraction(2.1740625, 6), '2.174063');
      expect(formatMaxFraction(999.99995, 4), '1,000');
      expect(formatMaxFraction(1234567.5, 0), '1,234,568');
      expect(formatMaxFraction(0.00004, 4), '0');
      expect(formatMaxFraction(-0.00001, 4), '-0');
      expect(formatFixed(58.7, 2), '58.70');
      expect(formatFixed(0.05, 1), '0.1');
      expect(formatFixed(1e15, 2), '1,000,000,000,000,000.00');
      expect(formatMaxSignificant(12345678, 7), '12,345,680');
      expect(formatMaxSignificant(0.000012345678, 4), '0.00001235');
      expect(formatMaxSignificant(0, 4), '0');
    });

    test('rounding helpers', () {
      expect(roundTo10(0.1 + 0.2), 0.3);
      expect(roundToPrecision12(1.6093440000000001), 1.609344);
      expect(superscript(-11), '⁻¹¹');
    });
  });

  group('Expression parser', () {
    test('precedence and associativity', () {
      expect(evaluateExpression('2+3*4'), 14);
      expect(evaluateExpression('2-3-4'), -5);
      expect(evaluateExpression('8/2/2'), 2);
      expect(evaluateExpression('2**3**2'), 512);
      expect(evaluateExpression('-5*3'), -15);
      expect(evaluateExpression('200*15%'), 30);
      expect(evaluateExpression('1.5e-7*2'), 3e-7);
      expect(evaluateExpression('.5+12.'), 12.5);
    });

    test('rejects what JavaScript rejects', () {
      expect(() => evaluateExpression(''), throwsA(isA<ExpressionError>()));
      expect(() => evaluateExpression('5+'), throwsA(isA<ExpressionError>()));
      expect(() => evaluateExpression('5%%'), throwsA(isA<ExpressionError>()));
      expect(() => evaluateExpression('2(3)'), throwsA(isA<ExpressionError>()));
    });
  });

  group('Standard and Scientific', () {
    test('keypad rules', () {
      expect(press('5 + * 2 =').result, '10'); // a second operator replaces the first
      expect(press('* 5').tokens, ['5']); // only a minus can start
      expect(press('1 . . 5').tokens.join(), '1.5'); // one point per number
      expect(press('. 5').tokens.join(), '0.5');
      expect(press('1 / 0 =').result, 'Error');
      expect(press('1 / 3 =').result, '0.3333333333');
      expect(press('12 * 3 pow 2').prettyExpression, '12×3^2');
    });

    test('History gets the expression and the result', () {
      final engine = press('2 - 3 * 4');
      expect(engine.calculate(), const HistoryEntry('2−3×4', '-10'));
      expect(engine.calculate(), isNull); // nothing left to work out
    });

    test('function keys use the last result after =', () {
      expect(press('2 + 3 = sq =').result, '25');
      expect(press('9 0 sin =').result, '1');
      expect(press('3 cos =', deg: false).result, '-0.9899924966');
      expect(press('5 fact =').result, '120');
    });

    test('a negative computed number keeps its sign as a whole', () {
      expect(press('3 - 0.5 sign =').result, '3.5');
      expect(press('5 sign pow 2 =').result, '25'); // (−5)²
      expect(press('- 5 pow 2 =').result, '-25'); // −(5²)
      expect(press('3 - 5 sign').prettyExpression, '3−(−5)');
    });

    test('a function after π or e keeps the rest of the sum', () {
      expect(press('2 + pi sq =').result, '11.8696044011');
      expect(press('12 + e ln =').result, '13');
      expect(press('1 + 5 sq sq =').result, '626');
    });

    test('an operator continues from the last result', () {
      expect(press('5 + 3 = + 2 =').result, '10');
      expect(press('5 + 3 = - 2 =').result, '6');
      expect(press('2 + 3 = pow 2 =').result, '25');
      expect(press('1 / 3 = * 3 =').result, '1'); // full precision, not 0.9999999999
      expect(press('1 / 0 = + 2 =').result, '2'); // nothing to continue from after Error
    });

    test('numbers next to π, e or a result multiply, never glue digits', () {
      expect(press('2 pi =').result, '6.2831853072');
      expect(press('2 sq 5 =').result, '20');
      expect(press('2 pi').prettyExpression, '2×3.1415926536');
    });

    test('no leading zeros', () {
      expect(press('0 1 0 + 1 =').result, '11');
      expect(press('0 0 . 5').tokens.join(), '0.5');
    });

    test('xʸ and operators replace each other; a minus after xʸ is a negative exponent', () {
      expect(press('2 pow pow 3 =').result, '8');
      expect(press('2 pow * 3 =').result, '6');
      expect(press('2 pow - 3 =').result, '0.125');
    });

    test('math errors show at once', () {
      expect(press('9 0 tan').result, 'Error');
      expect(press('1 sign sqrt').result, 'Error');
      expect(press('0 ln').result, 'Error');
      expect(press('3.5 fact').result, 'Error');
      expect(press('1 7 1 fact').result, 'Error');
      expect(press('1 sign sqrt').tokens, isEmpty);
      expect(press('1 sign sqrt').lastResult, isNull);
    });
  });

  group('Programmer', () {
    ProgrammerEngine run(String keys, {int width = 32}) {
      final engine = ProgrammerEngine()..setWidth(width);
      for (final k in keys.split(' ')) {
        if (ProgrammerEngine.isOp(k)) {
          engine.addOp(k);
        } else if (k == '=') {
          engine.calculate();
        } else {
          for (final d in k.split('')) {
            engine.addDigit(d);
          }
        }
      }
      return engine;
    }

    test('wraps to the bit width, two\'s complement', () {
      expect(run('127 + 1 =', width: 8).resultText, '-128');
      final e = run('1 << 63 =', width: 64);
      expect(e.readout(NumberBase.hex), '8000 0000 0000 0000');
    });

    test('typed numbers stay within the bit width', () {
      expect(run('300', width: 8).resultText, '30'); // the last 0 would overflow
      expect(run('127', width: 8).resultText, '127');
      expect(run('128', width: 8).resultText, '12'); // 8-bit signed DEC goes up to 127
      final hex = ProgrammerEngine()
        ..setWidth(8)
        ..setBase(NumberBase.hex);
      for (final d in ['F', 'F', 'F']) {
        hex.addDigit(d);
      }
      expect(hex.resultText, 'FF');
      expect(run('007').resultText, '7'); // no leading zeros
    });

    test('digits the base can\'t use are ignored', () {
      final e = ProgrammerEngine()..setBase(NumberBase.oct);
      expect(e.digitEnabled('8'), isFalse);
      e
        ..addDigit('8')
        ..addDigit('7');
      expect(e.resultText, '7');
    });

    test('a huge shift shows Error instead of freezing', () {
      final e = run('1 << 99999999 =');
      expect(e.resultText, 'Error');
    });

    test('History names the base', () {
      final e = ProgrammerEngine()..setBase(NumberBase.hex);
      e
        ..addDigit('F')
        ..addOp('+')
        ..addDigit('1');
      expect(e.calculate(), const HistoryEntry('F + 1 (HEX)', '10'));
    });
  });

  group('Converters', () {
    test('temperature never goes below absolute zero', () {
      expect(Temperature.convert(0, TempUnit.k, TempUnit.c), -273.15);
      expect(Temperature.convert(-459.67, TempUnit.f, TempUnit.k), 0);
      expect(Temperature.formula(TempUnit.c, TempUnit.f), '°F = °C × 9/5 + 32');
    });

    test('speed and time', () {
      final kph = speedUnits.unit('kph'), mph = speedUnits.unit('mph'), mach = speedUnits.unit('mach');
      expect(UnitConverter.resultText(100, kph, mph), '62.137119 mph');
      expect(UnitConverter.resultText(2, mach, mach), 'Mach 2');
      expect(UnitConverter.formatNumber(3.2e-11), '3.2 × 10⁻¹¹');
      final min = timeUnits.unit('min'), h = timeUnits.unit('h');
      expect(UnitConverter.historyEntry('90', timeUnits, min, h), const HistoryEntry('90 min', '1.5 h'));
    });
  });

  group('BMI', () {
    test('categories at the boundaries', () {
      expect(BmiCategory.of(18.4), BmiCategory.under);
      expect(BmiCategory.of(18.5), BmiCategory.healthy);
      expect(BmiCategory.of(24.9), BmiCategory.healthy);
      expect(BmiCategory.of(25), BmiCategory.over);
      expect(BmiCategory.of(30), BmiCategory.obese);
    });

    test('switching straight back restores what was typed', () {
      final model = BmiModel()
        ..setBox(BmiBox.cm, '170')
        ..setBox(BmiBox.weight, '65')
        ..switchSystem(UnitSystem.us)
        ..switchSystem(UnitSystem.metric);
      expect(model.boxes[BmiBox.cm], '170'); // not 169.9 from rounding twice
      expect(model.boxes[BmiBox.weight], '65');
    });
  });
}
