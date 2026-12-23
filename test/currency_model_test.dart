// The Currency screen's model, with a fake rate service and fake storage:
// no real network calls.

import 'dart:convert';
import 'dart:io';

import 'package:calculator_mobile/logic/api.dart';
import 'package:calculator_mobile/logic/currency.dart';
import 'package:calculator_mobile/logic/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const currenciesBody = [
  {'iso_code': 'USD', 'name': 'United States Dollar', 'type': 'currency'},
  {'iso_code': 'PHP', 'name': 'Philippine Peso', 'type': 'currency'},
  {'iso_code': 'EUR', 'name': 'Euro', 'type': 'currency'},
  {'iso_code': 'JPY', 'name': 'Japanese Yen', 'type': 'currency'},
  {'iso_code': 'XAU', 'name': 'Gold', 'type': 'metal'},
];

/// A fake Frankfurter v2: /currencies and /rate/FROM/TO.
class FakeApi {
  final rates = <String, double>{'USD/PHP': 58.712, 'PHP/USD': 0.017032, 'EUR/JPY': 162.5};
  final requests = <String>[];
  bool down = false;
  bool offline = false;

  late final client = MockClient((request) async {
    final path = request.url.path.replaceFirst('/v2', '');
    requests.add(path);
    if (offline) throw const SocketException('Failed host lookup: api.frankfurter.dev');
    if (down) return http.Response('{"message":"unavailable"}', 503);
    if (path == '/currencies') return http.Response(jsonEncode(currenciesBody), 200);
    final m = RegExp(r'^/rate/([A-Z]+)/([A-Z]+)$').firstMatch(path);
    if (m == null) return http.Response('{"message":"not found"}', 404);
    final rate = rates['${m[1]}/${m[2]}'];
    if (rate == null) return http.Response('{"message":"invalid currency: ${m[2]}"}', 422);
    return http.Response(jsonEncode({'date': '2026-12-04', 'base': m[1], 'quote': m[2], 'rate': rate}), 200);
  });
}

void main() {
  late FakeApi api;
  late MemoryStore store;
  late DateTime now;

  CurrencyModel model() => CurrencyModel(store: store, client: api.client, clock: () => now);

  setUp(() {
    api = FakeApi();
    store = MemoryStore();
    now = DateTime(2026, 12, 4, 9, 30);
  });

  test('loads the list and the USD → PHP rate, and saves both', () async {
    final m = model();
    await Future.wait([m.loadCurrencies(), m.loadRate()]);
    expect(m.currencies.map((c) => c.code), ['EUR', 'JPY', 'PHP', 'USD']); // currencies only, sorted
    expect(m.rateText, '1 USD = 58.712 PHP');
    expect(m.convertedText(100), '5,871.20 PHP');
    expect(m.dateText, 'Fri, Dec 4, 2026');
    expect(m.fetchedText, 'Today, 9:30 AM');
    expect(m.status().kind, StatusKind.none);
    expect(m.historyEntry('100'), isNotNull);
    expect(store.data.keys, containsAll([storeList, storeRates]));
  });

  test('reuses a rate for 10 minutes, then fetches it again', () async {
    final m = model();
    await m.loadRate();
    now = now.add(const Duration(minutes: 9));
    await m.loadRate();
    expect(api.requests.where((p) => p.startsWith('/rate')), hasLength(1));
    now = now.add(const Duration(minutes: 2));
    await m.loadRate();
    expect(api.requests.where((p) => p.startsWith('/rate')), hasLength(2));
  });

  test('Refresh always fetches', () async {
    final m = model();
    await m.loadRate();
    await m.loadRate(force: true);
    expect(api.requests.where((p) => p.startsWith('/rate')), hasLength(2));
  });

  test('offline with a saved rate: shows it, marked as possibly outdated', () async {
    await model().loadRate(); // saves the rate
    now = now.add(const Duration(days: 2));
    api.offline = true;
    final m = model();
    await m.loadRate();
    expect(m.rate!.saved, isTrue);
    expect(m.rateText, '1 USD = 58.712 PHP');
    expect(m.dateText, 'Fri, Dec 4, 2026 (saved)');
    final status = m.status();
    expect(status.kind, StatusKind.warning);
    expect(
      status.text,
      'No internet connection. Check your connection, then retry. '
      'Showing a saved rate from Fri, Dec 4, 2026. It may be outdated.',
    );
  });

  test('offline with nothing saved: an error and no made-up rate', () async {
    api.offline = true;
    final m = model();
    await m.loadRate();
    expect(m.rate, isNull);
    expect(m.rateText, '—');
    expect(m.status().kind, StatusKind.error);
    expect(m.historyEntry('100'), isNull);
  });

  test('service errors get a clear message', () async {
    api.down = true;
    final m = model();
    await m.loadRate();
    expect(m.status().text, 'The rate service is unavailable right now (error 503).');
    api.down = false;
    m.setTo('JPY'); // USD/JPY isn't in the fake service
    await Future<void>.delayed(Duration.zero);
    expect(m.status().text, "JPY isn't supported by the rate service.");
  });

  test('swap loads the other direction', () async {
    final m = model();
    await m.loadRate();
    m.swap();
    await Future<void>.delayed(Duration.zero);
    expect(m.pairKey, 'PHP/USD');
    expect(m.rateText, '1 PHP = 0.017032 USD');
  });

  test('a slow answer for an old pair does not replace the new one', () async {
    final m = model();
    final first = m.loadRate(); // USD/PHP, still on its way
    m.setFrom('EUR');
    m.setTo('JPY');
    await first;
    await Future<void>.delayed(Duration.zero);
    expect(m.pairKey, 'EUR/JPY');
    expect(m.rateText, '1 EUR = 162.5 JPY');
  });

  test('a saved list less than a day old is used without a request', () async {
    await model().loadCurrencies();
    api.requests.clear();
    now = now.add(const Duration(hours: 23));
    final m = model();
    await m.loadCurrencies();
    expect(api.requests, isEmpty);
    expect(m.names['PHP'], 'Philippine Peso');
  });

  test('search puts the best matches first', () async {
    final m = model();
    await m.loadCurrencies();
    expect(m.search('p').map((c) => c.code), ['PHP', 'JPY']); // code prefix first, then name contains
    expect(m.search('yen').map((c) => c.code), ['JPY']);
    expect(m.search('dollar').map((c) => c.code), ['USD']);
    expect(m.search('eur').first.code, 'EUR');
  });

  test('parseRate rejects a reply for another pair', () {
    expect(
      () => parseRate({'date': '2026-12-04', 'base': 'EUR', 'quote': 'PHP', 'rate': 1.0}, 'USD', 'PHP'),
      throwsA(isA<ApiError>().having((e) => e.kind, 'kind', ApiErrorKind.format)),
    );
    expect(
      () => parseRate({'date': '2026-12-04', 'rate': 0}, 'USD', 'PHP'),
      throwsA(isA<ApiError>().having((e) => e.kind, 'kind', ApiErrorKind.empty)),
    );
  });
}
