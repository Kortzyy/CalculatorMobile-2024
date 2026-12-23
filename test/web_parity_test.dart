// Checks the app's calculators against the web app. The fixture holds what
// the web app's own scripts showed for the same key presses and inputs; see
// test/fixtures/README.md for how it was made.
//

import 'dart:convert';
import 'dart:io';

import 'package:calculator_mobile/logic/api.dart';
import 'package:calculator_mobile/logic/bmi.dart';
import 'package:calculator_mobile/logic/currency.dart';
import 'package:calculator_mobile/logic/history_entry.dart';
import 'package:calculator_mobile/logic/programmer_engine.dart';
import 'package:calculator_mobile/logic/read_result.dart';
import 'package:calculator_mobile/logic/standard_engine.dart';
import 'package:calculator_mobile/logic/temperature.dart';
import 'package:calculator_mobile/logic/unit_converter.dart';
import 'package:flutter_test/flutter_test.dart';

late final Map<String, dynamic> web;

List<Map<String, dynamic>> section(String name) => (web[name] as List).cast<Map<String, dynamic>>();

double toDouble(Object? n) => (n as num).toDouble();

/// The web's readValue() result: {value}, {hint} or {error}.
Map<String, Object?> asWebRead(ReadResult r) => {
  if (r.value != null) 'value': r.value,
  if (r.hint != null) 'hint': r.hint,
  if (r.error != null) 'error': r.error,
};

Map<String, Object?> normalise(Map<String, dynamic> m) => {
  for (final e in m.entries) e.key: e.value is num ? (e.value as num).toDouble() : e.value,
};

void main() {
  setUpAll(() {
    web = jsonDecode(File('test/fixtures/web_parity.json').readAsStringSync()) as Map<String, dynamic>;
  });

  group('Standard and Scientific keypads', () {
    void runKeys(StandardEngine engine, List<String> keys, List<HistoryEntry> history) {
      for (final k in keys) {
        if (RegExp(r'^[0-9.]$').hasMatch(k)) {
          engine.addNumber(k);
        } else if (StandardEngine.operators.contains(k)) {
          engine.addOperator(k);
        } else if (k == '=') {
          final entry = engine.calculate();
          if (entry != null) history.insert(0, entry);
        } else if (k == 'C') {
          engine.clearAll();
        } else if (k == 'DEL') {
          engine.deleteLast();
        } else if (k == 'POW') {
          engine.addPower();
        } else if (k == 'RAD') {
          engine.isDeg = false;
        } else if (k == 'DEG') {
          engine.isDeg = true;
        } else {
          engine.applyFunction(SciFunction.values.byName(k));
        }
      }
    }

    for (final name in ['standard', 'scientific']) {
      test('$name matches the web for every key sequence', () {
        for (final row in section(name)) {
          final keys = (row['keys'] as List).cast<String>();
          final engine = StandardEngine();
          final history = <HistoryEntry>[];
          runKeys(engine, keys, history);
          final what = '$name ${keys.join(' ')}';
          expect(engine.tokens.join(), row['tokens'], reason: '$what: expression');
          expect(engine.prettyExpression, row['operation'], reason: '$what: expression line');
          expect(engine.result, row['result'], reason: '$what: result');
          expect([for (final h in history) h.result], row['history'], reason: '$what: history');
          expect([for (final h in history) h.expression], row['historyExpressions'], reason: '$what: history');
        }
      });
    }
  });

  test('Programmer matches the web for every key sequence', () {
    for (final row in section('programmer')) {
      final keys = (row['keys'] as List).cast<String>();
      final engine = ProgrammerEngine();
      final history = <Map<String, String>>[];
      for (final k in keys) {
        if (RegExp(r'^[0-9A-F]$').hasMatch(k)) {
          if (engine.digitEnabled(k)) engine.addDigit(k); // the web disables the others
        } else if (ProgrammerEngine.isOp(k)) {
          engine.addOp(k);
        } else if (k == '=') {
          final entry = engine.calculate();
          if (entry != null) history.insert(0, {'expression': entry.expression, 'result': entry.result});
        } else if (k == 'DEL') {
          engine.backspace();
        } else if (k == 'NOT') {
          engine.not();
        } else if (k.startsWith('W')) {
          engine.setWidth(int.parse(k.substring(1)));
        } else {
          engine.setBase(NumberBase.values.firstWhere((b) => b.label == k));
        }
      }
      final what = 'programmer ${keys.join(' ')}';
      expect(engine.resultText, row['result'], reason: '$what: result');
      expect(engine.operationText, row['operation'], reason: '$what: operation');
      final readouts = row['readouts'] as Map<String, dynamic>;
      for (final b in NumberBase.values) {
        expect(engine.readout(b), readouts[b.label], reason: '$what: ${b.label} readout');
      }
      expect(history, row['history'], reason: '$what: history');
    }
  });

  group('Speed and Time', () {
    test('number format', () {
      for (final row in section('converterFormat')) {
        expect(UnitConverter.formatNumber(toDouble(row['value'])), row['text'], reason: '${row['value']}');
      }
    });

    test('every unit pair', () {
      final sets = {'speed': speedUnits, 'time': timeUnits};
      final rows = section('converter');
      expect(rows, hasLength(7 * (6 * 6 + 9 * 9)));
      for (final row in rows) {
        final set = sets[row['set']]!;
        final from = set.unit(row['from'] as String), to = set.unit(row['to'] as String);
        expect(
          UnitConverter.resultText(toDouble(row['value']), from, to),
          row['text'],
          reason: '${row['value']} ${row['from']} → ${row['to']}',
        );
      }
    });

    test('reading the box and the formula line', () {
      final sets = {'speed': speedUnits, 'time': timeUnits};
      for (final row in section('converterReads')) {
        final set = sets[row['set']]!;
        if (row.containsKey('input')) {
          expect(
            asWebRead(UnitConverter.read(row['input'] as String, set)),
            normalise(row['out'] as Map<String, dynamic>),
            reason: '${row['set']} "${row['input']}"',
          );
        } else {
          expect(
            UnitConverter.formula(set.unit(row['from'] as String), set.unit(row['to'] as String)),
            row['formula'],
            reason: '${row['from']} → ${row['to']}',
          );
        }
      }
    });
  });

  test('Temperature: reading, converting and formatting', () {
    final units = {'C': TempUnit.c, 'F': TempUnit.f, 'K': TempUnit.k};
    for (final row in section('temperature')) {
      final from = units[row['from']]!, to = units[row['to']]!;
      final read = Temperature.read(row['input'] as String, from);
      final what = '"${row['input']}" ${row['from']} → ${row['to']}';
      expect(asWebRead(read), normalise(row['read'] as Map<String, dynamic>), reason: what);
      if (read.value != null) {
        final entry = Temperature.historyEntry(row['input'] as String, from, to)!;
        expect(entry.expression, row['expression'], reason: '$what: expression');
        expect(entry.result, row['result'], reason: '$what: result');
      }
    }
  });

  group('BMI', () {
    test('results, messages and History', () {
      for (final row in section('bmi')) {
        final c = row['case'] as Map<String, dynamic>;
        final model = BmiModel()..system = c['system'] == 'us' ? UnitSystem.us : UnitSystem.metric;
        model.setBox(BmiBox.cm, c['cm'] as String? ?? '');
        model.setBox(BmiBox.ft, c['ft'] as String? ?? '');
        model.setBox(BmiBox.inch, c['in'] as String? ?? '');
        model.setBox(BmiBox.weight, c['weight'] as String);
        final view = model.view();
        final what = c.toString();
        expect(view.result, row['result'], reason: '$what: result');
        expect(view.operation, row['operation'], reason: '$what: operation');
        expect(view.categoryText, row['category'], reason: '$what: category');
        expect(view.range, row['range'], reason: '$what: healthy range');
        final heightMsg = view.height.error ?? view.height.hint ?? '';
        final weightMsg = view.weight.error ?? view.weight.hint ?? '';
        expect(heightMsg, row['heightMsg'], reason: '$what: height message');
        expect(weightMsg, row['weightMsg'], reason: '$what: weight message');
        final marker = row['marker'] as String?;
        if (marker == null) {
          expect(view.markerPosition, isNull, reason: '$what: marker');
        } else {
          final webPos = double.parse(marker.replaceAll('%', '')) / 100;
          expect(view.markerPosition, closeTo(webPos, 1e-9), reason: '$what: marker');
        }
        final entry = model.historyEntry();
        final history = [
          if (entry != null) {'expression': entry.expression, 'result': entry.result},
        ];
        expect(history, row['history'], reason: '$what: history');
      }
    });

    test('switching units copies the values across', () {
      for (final row in section('bmiSwitch')) {
        final c = row['case'] as Map<String, dynamic>;
        final model = BmiModel()
          ..setBox(BmiBox.cm, c['cm'] as String)
          ..setBox(BmiBox.weight, c['weight'] as String)
          ..switchSystem(UnitSystem.us);
        final us = row['us'] as Map<String, dynamic>;
        expect(model.boxes[BmiBox.ft], us['ft'], reason: '$c ft');
        expect(model.boxes[BmiBox.inch], us['in'], reason: '$c in');
        expect(model.boxes[BmiBox.weight], us['weight'], reason: '$c lb');
        model
          ..edited = true
          ..switchSystem(UnitSystem.metric);
        final back = row['back'] as Map<String, dynamic>;
        expect(model.boxes[BmiBox.cm], back['cm'], reason: '$c back to cm');
        expect(model.boxes[BmiBox.weight], back['weight'], reason: '$c back to kg');
      }
    });
  });

  group('Currency', () {
    test('money format for each currency\'s decimals', () {
      for (final row in section('money')) {
        expect(
          formatMoney(toDouble(row['value']), row['code'] as String),
          row['text'],
          reason: '${row['value']} ${row['code']}',
        );
      }
    });

    test('reading the amount box', () {
      for (final row in section('amounts')) {
        final r = readAmount(row['input'] as String);
        final out = row['out'] as Map<String, dynamic>;
        expect(r.value, out['value'] == null ? isNull : toDouble(out['value']), reason: '"${row['input']}" value');
        expect(r.error, out['error'], reason: '"${row['input']}" error');
        expect(r.empty, out['empty'] ?? false, reason: '"${row['input']}" empty');
      }
    });

    test('rate and date format', () {
      for (final row in section('numberFmt')) {
        expect(formatAmount(toDouble(row['value'])), row['text']);
      }
      for (final row in section('rateDates')) {
        expect(formatRateDate(row['iso'] as String), row['text']);
      }
    });

    test('error messages', () {
      const kinds = {
        'offline': ApiErrorKind.offline,
        'network': ApiErrorKind.network,
        'timeout': ApiErrorKind.timeout,
        'format': ApiErrorKind.format,
        'empty': ApiErrorKind.empty,
        'http': ApiErrorKind.http,
      };
      for (final row in section('errors')) {
        final e = row['error'] as List;
        final err = ApiError(
          kinds[e[0]]!,
          status: e.length > 1 ? e[1] as int : 0,
          detail: e.length > 2 ? e[2] as String : '',
        );
        expect(describeError(err, 'USD', 'PHP'), row['text'], reason: '$e');
      }
    });
  });
}
