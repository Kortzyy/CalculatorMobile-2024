// The app on a phone-sized screen: key presses, History, the side menu and
// the Currency screen with a fake rate service.

import 'dart:convert';

import 'package:calculator_mobile/app.dart';
import 'package:calculator_mobile/app_state.dart';
import 'package:calculator_mobile/logic/currency.dart';
import 'package:calculator_mobile/logic/key_value_store.dart';
import 'package:calculator_mobile/pages/currency_page.dart';
import 'package:calculator_mobile/shell/app_shell.dart' show lastPageKey;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void usePhone(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);
  addTearDown(tester.view.reset);
}

Future<void> tapKey(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> tapKeys(WidgetTester tester, List<String> labels) async {
  for (final l in labels) {
    await tapKey(tester, l);
  }
}

void main() {
  testWidgets('Standard: 12 + 7 = shows 19, and History copies it', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });

    await tester.pumpWidget(CalculatorApp(store: MemoryStore()));
    await tester.pumpAndSettle();
    expect(find.text('Standard'), findsWidgets);

    await tapKeys(tester, ['1', '2', 'Add', '7', 'Equals']);
    await tester.pumpAndSettle();
    expect(find.text('19'), findsOneWidget);

    await tapKey(tester, 'History');
    await tester.pumpAndSettle();
    final entry = find.bySemanticsLabel('12+7, result 19');
    expect(entry, findsOneWidget);

    await tester.tap(entry);
    await tester.pump();
    expect(copied, '19');
    expect(find.text('Copied'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    semantics.dispose();
  });

  testWidgets('the side menu switches calculators and remembers the last one', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    final store = MemoryStore();
    await tester.pumpWidget(CalculatorApp(store: store));
    await tester.pumpAndSettle();

    for (final calc in [
      CalcId.scientific,
      CalcId.programmer,
      CalcId.temperature,
      CalcId.speed,
      CalcId.time,
      CalcId.bmi,
    ]) {
      await tapKey(tester, 'Menu');
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(calc.title));
      await tester.pumpAndSettle();
      expect(find.text(calc.title), findsWidgets, reason: calc.title);
      expect(store.data[lastPageKey], calc.name);
      expect(tester.takeException(), isNull, reason: '${calc.title} overflowed or threw');
    }
    semantics.dispose();
  });

  testWidgets('Scientific: 2 + π x² = keeps the 2', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(CalculatorApp(store: MemoryStore(), initial: CalcId.scientific));
    await tester.pumpAndSettle();
    await tapKeys(tester, ['2', 'Add', 'Pi', 'Square', 'Equals']);
    await tester.pumpAndSettle();
    expect(find.text('11.8696044011'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Programmer: HEX digits only work in HEX', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(CalculatorApp(store: MemoryStore(), initial: CalcId.programmer));
    await tester.pumpAndSettle();
    await tapKey(tester, 'F'); // disabled in DEC
    await tester.pumpAndSettle();
    expect(find.text('F'), findsOneWidget); // only the key itself
    semantics.dispose();
  });

  testWidgets('screen readers hear what each text box is for', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    const labels = {
      CalcId.bmi: ['Height in centimeters', 'Weight'],
      CalcId.temperature: ['Temperature'],
      CalcId.speed: ['Speed'],
      CalcId.time: ['Duration'],
    };
    for (final MapEntry(key: calc, value: names) in labels.entries) {
      await tester.pumpWidget(CalculatorApp(key: ValueKey(calc), store: MemoryStore(), initial: calc));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      for (final (i, name) in names.indexed) {
        expect(tester.getSemantics(fields.at(i)).label, startsWith(name), reason: calc.title);
      }
    }
    semantics.dispose();
  });

  testWidgets('every screen fits a small phone without scrolling errors', (tester) async {
    usePhone(tester, size: const Size(360, 640));
    for (final calc in CalcId.values) {
      await tester.pumpWidget(CalculatorApp(key: ValueKey(calc), store: MemoryStore(), initial: calc));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: calc.title);
    }
    // Let the Currency screen's request fail and finish before the test ends
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  group('Currency', () {
    Future<CurrencyModel> pumpCurrency(WidgetTester tester, {required bool online}) async {
      usePhone(tester);
      final store = MemoryStore();
      final yesterday = DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch;
      store.data[storeRates] = jsonEncode({
        'USD/PHP': {'rate': 57.9, 'date': '2026-12-03', 'fetchedAt': yesterday},
      });
      final client = MockClient((request) async {
        if (!online) throw http.ClientException('Connection failed');
        if (request.url.path.endsWith('/currencies')) {
          return http.Response(
            jsonEncode([
              {'iso_code': 'USD', 'name': 'United States Dollar', 'type': 'currency'},
              {'iso_code': 'PHP', 'name': 'Philippine Peso', 'type': 'currency'},
            ]),
            200,
          );
        }
        return http.Response(jsonEncode({'date': '2026-12-04', 'base': 'USD', 'quote': 'PHP', 'rate': 58.712}), 200);
      });
      final model = CurrencyModel(store: store, client: client);
      final history = HistoryStore();
      addTearDown(history.dispose);
      await tester.pumpWidget(
        AppScope(
          history: history,
          store: store,
          child: MaterialApp(
            theme: buildTheme(),
            home: Scaffold(body: CurrencyPage(model: model)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return model;
    }

    testWidgets('shows the live rate and converts the amount', (tester) async {
      final model = await pumpCurrency(tester, online: true);
      expect(model.rateText, '1 USD = 58.712 PHP');
      expect(find.textContaining('58.71'), findsWidgets);
      await tester.enterText(find.byType(TextField).first, '100');
      await tester.pumpAndSettle();
      expect(find.textContaining('5,871.20'), findsWidgets);
    });

    testWidgets('offline: shows the saved rate with a warning, never a made-up one', (tester) async {
      final model = await pumpCurrency(tester, online: false);
      expect(model.rate!.saved, isTrue);
      expect(find.textContaining('It may be outdated'), findsOneWidget);
      expect(find.textContaining('57.90'), findsWidgets);
    });
  });
}
