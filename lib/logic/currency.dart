// Currency converter. A port of currency.js.
// Reference rates from the Frankfurter API (v2): free, no API key.
// https://www.frankfurter.dev/
//
// Only real rates are shown. When the service can't be reached, the last
// rate fetched for the pair is shown with a note that it may be outdated;
// with no saved rate, the error is shown instead.

import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import 'format.dart';
import 'standard_engine.dart' show HistoryEntry;

const apiBase = 'https://api.frankfurter.dev/v2';
const requestTimeout = Duration(seconds: 10);
const listTtl = Duration(hours: 24); // currency list: re-fetch after one day
const rateTtl = Duration(minutes: 10); // a pair's rate: reuse for 10 minutes
const maxSaved = 30; // rates kept on the device
const maxAmount = 1e15;
const popularCodes = ['USD', 'PHP', 'EUR', 'GBP', 'JPY', 'KRW', 'SGD', 'AUD', 'CAD', 'CNY'];
const storeList = 'calculator.currency.list.v1';
const storeRates = 'calculator.currency.rates.v1';

/// Where the currency list and the rates are cached between launches.
abstract class KeyValueStore {
  String? read(String key);
  Future<void> write(String key, String value);
}

class MemoryStore implements KeyValueStore {
  final Map<String, String> data = {};

  @override
  String? read(String key) => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

class Currency {
  const Currency(this.code, this.name);
  final String code;
  final String name;

  Map<String, Object> toJson() => {'code': code, 'name': name};
}

class SavedRate {
  const SavedRate(this.rate, this.date, this.fetchedAt);
  final double rate;

  /// The rate's calendar day, `YYYY-MM-DD`.
  final String date;

  /// When this app got it, in milliseconds since the epoch.
  final int fetchedAt;

  Map<String, Object> toJson() => {'rate': rate, 'date': date, 'fetchedAt': fetchedAt};
}

/// The rate on screen, and whether it is a saved one shown after an error.
class ShownRate {
  const ShownRate(this.key, this.entry, {required this.saved});
  final String key;
  final SavedRate entry;
  final bool saved;
}

enum ApiErrorKind { offline, network, timeout, http, format, empty }

class ApiError implements Exception {
  const ApiError(this.kind, {this.status = 0, this.detail = ''});
  final ApiErrorKind kind;
  final int status;
  final String detail;

  @override
  String toString() => 'ApiError($kind, $status, $detail)';
}

enum ListState { loading, ready, error }

enum StatusKind { none, loading, warning, error }

class CurrencyStatus {
  const CurrencyStatus(this.kind, this.text);
  final StatusKind kind;
  final String text;
  bool get canRetry => kind == StatusKind.error || kind == StatusKind.warning;
}

// ── Formatting ──

final _dateFmt = DateFormat('EEE, MMM d, y', 'en_US');
final _timeFmt = DateFormat('h:mm a', 'en_US');
final _stampFmt = DateFormat('MMM d, y, h:mm a', 'en_US');

/// The number of decimals a currency is usually shown with (JPY 0, USD 2, KWD 3).
int currencyDigits(String code) {
  try {
    return NumberFormat.currency(locale: 'en_US', name: code).decimalDigits ?? 2;
  } on Object {
    return 2;
  }
}

/// Money with the currency's usual decimals. A tiny non-zero amount that
/// would round to 0.00 shows its first significant digits instead.
String formatMoney(double value, String code) {
  final digits = currencyDigits(code);
  if (value != 0 && double.parse(value.toStringAsFixed(digits)) == 0) {
    return formatMaxSignificant(value, 4);
  }
  return formatFixed(value, digits);
}

/// "2026-12-04" → "Fri, Dec 4, 2026".
String formatRateDate(String iso) {
  final parts = iso.split('-').map(int.parse).toList();
  return _dateFmt.format(DateTime.utc(parts[0], parts[1], parts[2]));
}

/// When the app last got the rate, in local time.
String formatFetched(int ms, DateTime now) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final sameDay = d.year == now.year && d.month == now.month && d.day == now.day;
  return sameDay ? 'Today, ${_timeFmt.format(d)}' : _stampFmt.format(d);
}

String formatAmount(double value) => formatMaxFraction(value, 10);

/// Turns any failure into a short message for the user.
String describeError(Object err, String from, String to) {
  if (err is! ApiError) return 'Something went wrong while loading exchange rates.';
  switch (err.kind) {
    case ApiErrorKind.offline:
      return 'No internet connection. Check your connection, then retry.';
    case ApiErrorKind.network:
      return "Couldn't reach the Frankfurter rate service. It may be down, or your network may be blocking it.";
    case ApiErrorKind.timeout:
      return 'The rate service took too long to respond.';
    case ApiErrorKind.format:
      return "The rate service sent a response that couldn't be read.";
    case ApiErrorKind.empty:
      return err.detail;
    case ApiErrorKind.http:
      break;
  }
  final bad = RegExp(r'invalid currency:\s*([A-Z0-9]+)', caseSensitive: false).firstMatch(err.detail)?.group(1);
  if (bad != null) return "${bad.toUpperCase()} isn't supported by the rate service.";
  if (err.status == 404 || err.status == 422) return 'No exchange rate is available for $from → $to.';
  if (err.status == 429) return 'Too many requests to the rate service. Wait a moment, then retry.';
  if (err.status >= 500) return 'The rate service is unavailable right now (error ${err.status}).';
  return 'The rate service returned an error (${err.status}).';
}

// ── Parsing ──

final _code = RegExp(r'^[A-Z]{3}$');
final _isoDate = RegExp(r'^\d{4}-\d{2}-\d{2}$');

List<Currency> parseCurrencies(Object? body) {
  if (body is! List) throw const ApiError(ApiErrorKind.format);
  final list = <Currency>[];
  for (final c in body) {
    if (c is! Map || c['type'] != 'currency') continue;
    final code = c['iso_code'];
    if (code is! String || !_code.hasMatch(code)) continue;
    final name = c['name'];
    list.add(Currency(code, name is String && name.trim().isNotEmpty ? name.trim() : code));
  }
  list.sort((a, b) => a.code.compareTo(b.code));
  if (list.isEmpty) throw const ApiError(ApiErrorKind.empty, detail: 'The rate service returned no currencies.');
  return list;
}

({double rate, String date}) parseRate(Object? body, String from, String to) {
  final map = body is Map ? body : const {};
  final rawRate = map['rate'];
  final rate = rawRate is num ? rawRate.toDouble() : double.nan;
  if (!rate.isFinite || rate <= 0) {
    throw ApiError(ApiErrorKind.empty, detail: 'No exchange rate was returned for $from → $to.');
  }
  final date = map['date'];
  if (date is! String || !_isoDate.hasMatch(date)) throw const ApiError(ApiErrorKind.format);
  final base = map['base'];
  final quote = map['quote'];
  if ((base != null && base != '' && base != from) || (quote != null && quote != '' && quote != to)) {
    throw const ApiError(ApiErrorKind.format);
  }
  return (rate: rate, date: date);
}

/// Reads the amount box.
({double? value, String? error, bool empty}) readAmount(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return (value: null, error: 'Enter an amount to convert.', empty: true);
  if (text.startsWith('-')) return (value: null, error: 'Enter a positive amount.', empty: false);
  // Allow thousands separators only in their proper places: 1,500.75
  final plain = RegExp(r'^\d{1,3}(,\d{3})+(\.\d*)?$').hasMatch(text) ? text.replaceAll(',', '') : text;
  if (!RegExp(r'^(\d+\.?\d*|\.\d+)$').hasMatch(plain)) {
    return (value: null, error: 'Enter a valid number, like 1500 or 99.95.', empty: false);
  }
  final value = double.parse(plain);
  if (value == 0) return (value: null, error: 'Enter an amount greater than 0.', empty: false);
  if (value > maxAmount) {
    return (value: null, error: 'Enter an amount up to 1,000,000,000,000,000.', empty: false);
  }
  return (value: value, error: null, empty: false);
}

/// The currency list, the rates and the requests behind the Currency screen.
class CurrencyModel extends ChangeNotifier {
  CurrencyModel({required this.store, http.Client? client, DateTime Function()? clock})
    : _client = client ?? http.Client(),
      _clock = clock ?? DateTime.now {
    _rates.addAll(_loadSavedRates());
  }

  final KeyValueStore store;
  final http.Client _client;
  final DateTime Function() _clock;

  String fromCode = 'USD';
  String toCode = 'PHP';

  List<Currency> currencies = const [];
  Map<String, String> names = const {};
  ListState listState = ListState.loading;
  String listError = '';
  Future<void>? _listRequest;

  final Map<String, SavedRate> _rates = {};
  ShownRate? _shown;
  String rateError = '';

  /// The pair whose rate is being fetched, and a number that changes with
  /// every request so an older answer can be told apart and ignored.
  String? _inFlightKey;
  int _requestId = 0;

  bool _disposed = false;

  String get pairKey => '$fromCode/$toCode';

  /// The rate for the selected pair, if one is on screen.
  ShownRate? get rate => _shown?.key == pairKey ? _shown : null;
  bool get loading => _inFlightKey == pairKey;

  String describe(String code) => names.containsKey(code) ? '$code · ${names[code]}' : code;

  int get _now => _clock().millisecondsSinceEpoch;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _client.close();
    super.dispose();
  }

  /// Loads the currency list and the rate for USD → PHP.
  void start() {
    loadCurrencies();
    loadRate();
  }

  // ── Storage ──

  Object? _readJson(String key) {
    try {
      final text = store.read(key);
      return text == null ? null : jsonDecode(text);
    } on Object {
      return null;
    }
  }

  Map<String, SavedRate> _loadSavedRates() {
    final saved = _readJson(storeRates);
    final map = <String, SavedRate>{};
    if (saved is! Map) return map;
    saved.forEach((key, e) {
      if (key is String && RegExp(r'^[A-Z]{3}/[A-Z]{3}$').hasMatch(key) && e is Map) {
        final rate = e['rate'];
        final date = e['date'];
        final fetchedAt = e['fetchedAt'];
        if (rate is num && rate.isFinite && rate > 0 && date is String && _isoDate.hasMatch(date) && fetchedAt is num) {
          map[key] = SavedRate(rate.toDouble(), date, fetchedAt.toInt());
        }
      }
    });
    return map;
  }

  void _saveRate(String key, SavedRate entry) {
    _rates[key] = entry;
    final newest = _rates.entries.toList()..sort((a, b) => b.value.fetchedAt.compareTo(a.value.fetchedAt));
    final keep = {for (final e in newest.take(maxSaved)) e.key: e.value.toJson()};
    unawaited(store.write(storeRates, jsonEncode(keep)).catchError((_) {}));
  }

  // ── API ──

  Future<Object?> _get(String path) async {
    final http.Response res;
    try {
      res = await _client
          .get(Uri.parse('$apiBase$path'), headers: const {'Accept': 'application/json', 'Cache-Control': 'no-cache'})
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const ApiError(ApiErrorKind.timeout);
    } on SocketException catch (e) {
      throw ApiError(_looksOffline(e) ? ApiErrorKind.offline : ApiErrorKind.network);
    } on http.ClientException {
      throw const ApiError(ApiErrorKind.network);
    }
    Object? body;
    var readable = true;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } on Object {
      readable = false;
    }
    if (res.statusCode < 200 || res.statusCode > 299) {
      final message = body is Map && body['message'] is String ? body['message'] as String : '';
      throw ApiError(ApiErrorKind.http, status: res.statusCode, detail: message);
    }
    if (!readable) throw const ApiError(ApiErrorKind.format);
    return body;
  }

  /// No route to any server: the phone is offline (or DNS is down).
  static bool _looksOffline(SocketException e) {
    final text = '${e.message} ${e.osError?.message ?? ''}'.toLowerCase();
    return text.contains('failed host lookup') ||
        text.contains('network is unreachable') ||
        text.contains('no address associated');
  }

  // ── Currency list ──

  Future<void> loadCurrencies() {
    final pending = _listRequest;
    if (pending != null) return pending;

    final saved = _readJson(storeList);
    final savedList = <Currency>[];
    int? savedAt;
    if (saved is Map) {
      final list = saved['list'];
      if (list is List) {
        for (final c in list) {
          if (c is Map && c['code'] is String && _code.hasMatch(c['code'] as String) && c['name'] is String) {
            savedList.add(Currency(c['code'] as String, c['name'] as String));
          }
        }
      }
      final at = saved['savedAt'];
      if (at is num) savedAt = at.toInt();
    }
    final age = savedAt == null ? -1 : _now - savedAt;
    if (savedList.isNotEmpty && age >= 0 && age < listTtl.inMilliseconds) {
      _setCurrencies(savedList);
      return Future.value();
    }

    listState = ListState.loading;
    listError = '';
    _changed();

    final request = () async {
      try {
        final list = parseCurrencies(await _get('/currencies'));
        unawaited(
          store
              .write(
                storeList,
                jsonEncode({
                  'savedAt': _now,
                  'list': [for (final c in list) c.toJson()],
                }),
              )
              .catchError((_) {}),
        );
        _setCurrencies(list);
      } on Object catch (err) {
        // An older saved list still works: currency names rarely change
        if (savedList.isNotEmpty) {
          _setCurrencies(savedList);
        } else {
          listState = ListState.error;
          listError = describeError(err, fromCode, toCode);
        }
      } finally {
        _listRequest = null;
        _changed();
      }
    }();
    _listRequest = request;
    return request;
  }

  void _setCurrencies(List<Currency> list) {
    currencies = list;
    names = {for (final c in list) c.code: c.name};
    listState = ListState.ready;
    listError = '';

    // A selected code the service doesn't list can't be converted: switch to a supported one
    String supported(String code, String other) {
      if (names.containsKey(code)) return code;
      for (final c in popularCodes) {
        if (names.containsKey(c) && c != other) return c;
      }
      return list.first.code;
    }

    final from = supported(fromCode, toCode);
    final to = supported(toCode, from);
    if (from != fromCode || to != toCode) {
      fromCode = from;
      toCode = to;
      loadRate();
    }
    _changed();
  }

  // ── Rates ──

  /// Shows the rate for the selected pair. Reuses a rate fetched in the last
  /// 10 minutes unless [force] (Refresh) is set. Only the newest request may
  /// update the screen.
  Future<void> loadRate({bool force = false}) async {
    final from = fromCode, to = toCode, key = pairKey;
    if (_inFlightKey == key) return; // this pair is already loading: no duplicate request
    final id = ++_requestId;

    final saved = _rates[key];
    final age = saved == null ? -1 : _now - saved.fetchedAt;
    if (!force && saved != null && age >= 0 && age < rateTtl.inMilliseconds) {
      _inFlightKey = null;
      _shown = ShownRate(key, saved, saved: false);
      rateError = '';
      _changed();
      return;
    }

    _inFlightKey = key;
    rateError = '';
    _changed();

    try {
      final parsed = parseRate(await _get('/rate/$from/$to'), from, to);
      final entry = SavedRate(parsed.rate, parsed.date, _now);
      _saveRate(key, entry);
      if (id != _requestId) return; // the user picked another pair meanwhile
      _shown = ShownRate(key, entry, saved: false);
    } on Object catch (err) {
      if (id != _requestId) return;
      rateError = describeError(err, from, to);
      _shown = saved != null ? ShownRate(key, saved, saved: true) : null;
    } finally {
      if (id == _requestId) _inFlightKey = null;
    }
    _changed();
  }

  /// Refresh Rates and Retry: re-fetch the rate, and the list if it failed.
  void refreshAll() {
    if (listState == ListState.error) loadCurrencies();
    loadRate(force: true);
  }

  /// Back in the app after a failure: try again on its own.
  void retryIfFailed() {
    if (rateError.isNotEmpty || listState == ListState.error) refreshAll();
  }

  void setFrom(String code) {
    if (code == fromCode) return;
    fromCode = code;
    _changePair();
  }

  void setTo(String code) {
    if (code == toCode) return;
    toCode = code;
    _changePair();
  }

  void swap() {
    final from = fromCode;
    fromCode = toCode;
    toCode = from;
    _changePair();
  }

  void _changePair() {
    rateError = '';
    _changed();
    loadRate();
  }

  // ── What the screen shows ──

  CurrencyStatus status() {
    final r = rate;
    if (loading) {
      return CurrencyStatus(StatusKind.loading, r != null ? 'Refreshing the rate…' : 'Getting the latest rate…');
    }
    if (rateError.isNotEmpty && r != null) {
      return CurrencyStatus(
        StatusKind.warning,
        '$rateError Showing a saved rate from ${formatRateDate(r.entry.date)}. It may be outdated.',
      );
    }
    if (rateError.isNotEmpty) return CurrencyStatus(StatusKind.error, rateError);
    if (listState == ListState.error) {
      return CurrencyStatus(StatusKind.error, "Couldn't load the currency list. $listError");
    }
    if (listState == ListState.loading) return const CurrencyStatus(StatusKind.loading, 'Loading currencies…');
    return const CurrencyStatus(StatusKind.none, '');
  }

  String convertedText(double amount) => '${formatMoney(amount * rate!.entry.rate, toCode)} $toCode';

  String get rateText => rate == null ? '—' : '1 $fromCode = ${formatAmount(rate!.entry.rate)} $toCode';

  String get dateText {
    final r = rate;
    if (r == null) return '—';
    return formatRateDate(r.entry.date) + (r.saved ? ' (saved)' : '');
  }

  String get fetchedText => rate == null ? '—' : formatFetched(rate!.entry.fetchedAt, _clock());

  HistoryEntry? historyEntry(String rawAmount) {
    final amount = readAmount(rawAmount);
    if (amount.value == null || rate == null) return null;
    return HistoryEntry('${formatAmount(amount.value!)} $fromCode', convertedText(amount.value!));
  }

  /// Search: best matches first (exact code, code prefix, name prefix, word
  /// prefix, anywhere).
  List<Currency> search(String query) {
    final q = query.trim().toLowerCase();
    final scored = <(int, Currency)>[];
    for (final c in currencies) {
      final code = c.code.toLowerCase(), name = c.name.toLowerCase();
      final score = code == q
          ? 0
          : code.startsWith(q)
          ? 1
          : name.startsWith(q)
          ? 2
          : name.split(RegExp(r"[\s()'-]+")).any((w) => w.startsWith(q))
          ? 3
          : name.contains(q)
          ? 4
          : -1;
      if (score >= 0) scored.add((score, c));
    }
    final indexed = scored.indexed.toList()
      ..sort((a, b) {
        final byScore = a.$2.$1.compareTo(b.$2.$1);
        return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
      });
    return [for (final e in indexed) e.$2.$2];
  }

  List<Currency> get popular => [
    for (final code in popularCodes)
      if (names.containsKey(code)) Currency(code, names[code]!),
  ];
}
