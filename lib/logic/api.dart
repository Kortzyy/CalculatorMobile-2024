// Reads JSON from a web service, and turns every way that can fail into an
// [ApiError] that a screen can explain.

import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:http/http.dart' as http;

const requestTimeout = Duration(seconds: 10);

enum ApiErrorKind { offline, network, timeout, http, format, empty }

class ApiError implements Exception {
  const ApiError(this.kind, {this.status = 0, this.detail = ''});
  final ApiErrorKind kind;

  /// The HTTP status, for [ApiErrorKind.http].
  final int status;
  final String detail;

  @override
  String toString() => 'ApiError($kind, $status, $detail)';
}

/// GETs [url] and decodes its JSON body. Throws an [ApiError] when it can't.
Future<Object?> fetchJson(http.Client client, Uri url, {Map<String, String> headers = const {}}) async {
  final http.Response res;
  try {
    res = await client
        .get(url, headers: {'Accept': 'application/json', 'Cache-Control': 'no-cache', ...headers})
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
bool _looksOffline(SocketException e) {
  final text = '${e.message} ${e.osError?.message ?? ''}'.toLowerCase();
  return text.contains('failed host lookup') ||
      text.contains('network is unreachable') ||
      text.contains('no address associated');
}
