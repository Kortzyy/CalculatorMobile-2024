// The app on a phone-sized screen: key presses, History, the side menu,
// Check for updates and About with a fake GitHub, and the Currency screen with
// a fake rate service.

import 'dart:convert';
import 'dart:io';

import 'package:calculator_mobile/app.dart';
import 'package:calculator_mobile/app_state.dart';
import 'package:calculator_mobile/logic/currency.dart';
import 'package:calculator_mobile/logic/key_value_store.dart';
import 'package:calculator_mobile/logic/update_checker.dart';
import 'package:calculator_mobile/pages/currency_page.dart';
import 'package:calculator_mobile/shell/app_shell.dart' show lastPageKey;
import 'package:calculator_mobile/shell/side_menu.dart';
import 'package:calculator_mobile/widgets/controls.dart';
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

/// "Check for updates" with a fake GitHub, which has no release when [tag] is
/// null. The release has these [files].
UpdateChecker fakeUpdates([String? tag, List<String> files = const []]) => UpdateChecker(
  installedVersion: '1.0.0',
  installedBuild: '7',
  client: MockClient(
    (_) async => tag == null
        ? http.Response('{"message":"Not Found"}', 404)
        : http.Response(
            jsonEncode({
              'tag_name': tag,
              'html_url': '$releasesPage/tag/$tag',
              'assets': [
                for (final file in files) {'browser_download_url': '$releasesPage/download/$tag/$file'},
              ],
            }),
            200,
          ),
  ),
);

/// Catches the links the app opens. [browser] says whether the phone has an app for them.
List<String> catchLinks(WidgetTester tester, {bool Function()? browser}) {
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  final opened = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher, (call) async {
    opened.add((call.arguments as Map)['url'] as String);
    return browser?.call() ?? true;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher, null));
  return opened;
}

Widget testApp({Key? key, KeyValueStore? store, UpdateChecker? updates, CalcId initial = CalcId.standard}) =>
    CalculatorApp(key: key, store: store ?? MemoryStore(), updates: updates ?? fakeUpdates(), initial: initial);

Future<void> tapKey(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> tapKeys(WidgetTester tester, List<String> labels) async {
  for (final l in labels) {
    await tapKey(tester, l);
  }
}

/// Opens [item], "Check for updates" or "About", from the side menu.
Future<void> openFromMenu(WidgetTester tester, String item, UpdateChecker updates) async {
  usePhone(tester);
  await tester.pumpWidget(testApp(updates: updates));
  await tester.pumpAndSettle();
  await tapKey(tester, 'Menu');
  await tester.pumpAndSettle();
  await tapKey(tester, item);
  await tester.pumpAndSettle();
  expect(find.bySemanticsLabel('Close menu'), findsNothing, reason: 'the menu closes behind the sheet');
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

    await tester.pumpWidget(testApp());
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
    await tester.pumpWidget(testApp(store: store));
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

  group('The side menu', () {
    Future<void> openMenu(WidgetTester tester, {CalcId initial = CalcId.standard, UpdateChecker? updates}) async {
      await tester.pumpWidget(testApp(initial: initial, updates: updates));
      await tester.pumpAndSettle();
      await tapKey(tester, 'Menu');
      await tester.pumpAndSettle();
    }

    testWidgets('fills the height and leaves room beside it to tap it closed', (tester) async {
      usePhone(tester, size: const Size(320, 700));
      final semantics = tester.ensureSemantics();
      await openMenu(tester);
      final panel = tester.getRect(find.byType(SideMenuPanel));
      expect(panel.top, 47 + 8); // under the status bar
      expect(panel.bottom, 700 - 34 - 8); // above the navigation bar
      expect(panel.right, lessThan(320 - 48));

      await tester.tapAt(const Offset(310, 350));
      await tester.pumpAndSettle();
      expect(find.byType(SideMenuPanel), findsNothing);
      semantics.dispose();
    });

    testWidgets('on a short screen, opens on the current calculator with the rest in place', (tester) async {
      usePhone(tester, size: const Size(740, 360));
      final semantics = tester.ensureSemantics();
      await openMenu(tester, initial: CalcId.time);
      for (final label in ['Close menu', 'Time', 'Check for updates', 'About']) {
        expect(find.bySemanticsLabel(label).hitTestable(), findsOneWidget, reason: label);
      }
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('keeps a hardware keyboard away from the calculator behind it, and closes on Esc', (tester) async {
      usePhone(tester);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await tapKeys(tester, ['1', '2', 'Add', '7', 'Equals', 'Menu']);
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.digit5, character: '5');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SideMenuPanel), findsNothing);
      expect(find.text('19'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape); // now it clears, as before
      await tester.pumpAndSettle();
      expect(find.text('19'), findsNothing);
      semantics.dispose();
    });

    testWidgets('shows the logo', (tester) async {
      usePhone(tester);
      await openMenu(tester);
      final logo = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).image?.image == const AssetImage('assets/logo.png'),
      );
      expect(tester.getSize(logo), const Size(40, 40));
    });

    testWidgets('opens from the title too', (tester) async {
      usePhone(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Standard'));
      await tester.pumpAndSettle();
      expect(find.byType(SideMenuPanel), findsOneWidget);
    });

    testWidgets('shows the version a check has found', (tester) async {
      usePhone(tester);
      final semantics = tester.ensureSemantics();
      final updates = fakeUpdates('v1.1.0');
      await updates.check();
      await openMenu(tester, updates: updates);
      expect(find.text('Version 1.0.0'), findsOneWidget);
      expect(find.bySemanticsLabel('Check for updates, version 1.1.0 is available'), findsOneWidget);
      expect(tester.getSize(find.byType(Tag)).height, lessThan(24));
      semantics.dispose();
    });
  });

  group('Check for updates', () {
    Future<void> openSheet(WidgetTester tester, UpdateChecker updates) =>
        openFromMenu(tester, 'Check for updates', updates);

    testWidgets("downloads a newer release's APK", (tester) async {
      final semantics = tester.ensureSemantics();
      var browser = false;
      final opened = catchLinks(tester, browser: () => browser);

      await openSheet(tester, fakeUpdates('v1.1.0', ['app-release.apk']));
      expect(find.text('A new version is available.'), findsOneWidget);
      expect(find.text('1.0.0'), findsOneWidget);
      expect(find.text('1.1.0'), findsOneWidget);

      // Without a browser, the address is shown instead
      await tapKey(tester, 'Download version 1.1.0');
      await tester.pumpAndSettle();
      expect(opened, ['$releasesPage/download/v1.1.0/app-release.apk']);
      expect(find.textContaining('Go to ${opened.single}'), findsOneWidget);

      browser = true;
      await tapKey(tester, 'Download version 1.1.0');
      await tester.pumpAndSettle();
      expect(opened, hasLength(2));
      expect(find.textContaining("Couldn't open your browser"), findsNothing);
      expect(find.textContaining('Open the downloaded file to install'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets("opens the release's page when there is no APK to download", (tester) async {
      final semantics = tester.ensureSemantics();
      final opened = catchLinks(tester);
      await openSheet(tester, fakeUpdates('v1.1.0'));
      expect(find.textContaining('Opens the release page on GitHub'), findsOneWidget);
      await tapKey(tester, 'Download version 1.1.0');
      expect(opened, ['$releasesPage/tag/v1.1.0']);
      semantics.dispose();
    });

    testWidgets("opens the release's page on an iPhone, which can't install an APK", (tester) async {
      final semantics = tester.ensureSemantics();
      final opened = catchLinks(tester);
      await openSheet(tester, fakeUpdates('v1.1.0', ['app-release.apk']));
      await tapKey(tester, 'Download version 1.1.0');
      expect(opened, ['$releasesPage/tag/v1.1.0']);
      semantics.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('says when the app is up to date, or nothing is released yet', (tester) async {
      final semantics = tester.ensureSemantics();
      await openSheet(tester, fakeUpdates('v1.0.0', ['app-release.apk']));
      expect(find.text('You have the latest version.'), findsOneWidget);
      expect(find.bySemanticsLabel('Check again'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Download')), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await openSheet(tester, fakeUpdates());
      expect(find.text('No releases have been published yet.'), findsOneWidget);
      semantics.dispose();
    });
  });

  testWidgets('the menu and About show the same name as the phone does under the icon', (tester) async {
    final android = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final ios = File('ios/Runner/Info.plist').readAsStringSync();
    expect(android, contains('android:label="$appName"'));
    expect(ios, contains(RegExp('<key>CFBundleDisplayName</key>\\s*<string>$appName</string>')));

    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    for (final button in ['Menu', 'About']) {
      await tapKey(tester, button);
      await tester.pumpAndSettle();
      expect(find.text(appName), findsOneWidget, reason: button);
    }
    semantics.dispose();
  });

  group('About', () {
    const upToDate = "You're in latest Version";

    testWidgets('shows the version, and says when it is the latest', (tester) async {
      final semantics = tester.ensureSemantics();
      await openFromMenu(tester, 'About', fakeUpdates('v1.0.0', ['app-release.apk']));
      expect(find.text('1.0.0'), findsOneWidget);
      expect(find.text('7'), findsWidgets); // the build, and the keypad's 7 behind the sheet
      expect(find.text(upToDate), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      // While nothing is released, nothing is newer
      await openFromMenu(tester, 'About', fakeUpdates());
      expect(find.text(upToDate), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('downloads a newer version', (tester) async {
      final semantics = tester.ensureSemantics();
      final opened = catchLinks(tester);
      await openFromMenu(tester, 'About', fakeUpdates('v1.1.0', ['app-release.apk']));
      expect(find.text(upToDate), findsNothing);
      await tapKey(tester, 'Download version 1.1.0');
      expect(opened, ['$releasesPage/download/v1.1.0/app-release.apk']);
      semantics.dispose();
    });

    testWidgets("says why it couldn't check, and checks again", (tester) async {
      final semantics = tester.ensureSemantics();
      http.Response Function() github = () => throw const SocketException('Failed host lookup');
      final client = MockClient((_) async => github());
      await openFromMenu(
        tester,
        'About',
        UpdateChecker(installedVersion: '1.0.0', installedBuild: '7', client: client),
      );
      expect(find.textContaining('No internet connection'), findsOneWidget);
      expect(find.text(upToDate), findsNothing);

      github = () => http.Response('{"tag_name":"v1.0.0"}', 200);
      await tapKey(tester, 'Check again');
      await tester.pumpAndSettle();
      expect(find.textContaining('No internet connection'), findsNothing);
      expect(find.text(upToDate), findsOneWidget);

      github = () => http.Response('{"tag_name":"v1.1.0"}', 200);
      await tapKey(tester, '$upToDate. Check again');
      await tester.pumpAndSettle();
      expect(find.text('Download version 1.1.0'), findsOneWidget);
      semantics.dispose();
    });
  });

  testWidgets('Scientific: 2 + π x² = keeps the 2', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(testApp(initial: CalcId.scientific));
    await tester.pumpAndSettle();
    await tapKeys(tester, ['2', 'Add', 'Pi', 'Square', 'Equals']);
    await tester.pumpAndSettle();
    expect(find.text('11.8696044011'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Programmer: HEX digits only work in HEX', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(testApp(initial: CalcId.programmer));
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
      await tester.pumpWidget(testApp(key: ValueKey(calc), initial: calc));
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
      await tester.pumpWidget(testApp(key: ValueKey(calc), initial: calc));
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
          updates: fakeUpdates(),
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
