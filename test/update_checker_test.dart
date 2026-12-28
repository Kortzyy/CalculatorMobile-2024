// "Check for updates", with a fake GitHub: no real network calls.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:calculator_mobile/logic/update_checker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const page = 'https://github.com/Kortzyy/CalculatorMobile-2024/releases/tag/v1.1.0';

const downloads = 'https://github.com/Kortzyy/CalculatorMobile-2024/releases/download/v1.1.0';

/// GitHub's answer for its newest release, with [files] attached to it.
http.Response release(Object? tag, {String url = page, List<String> files = const []}) => http.Response(
  jsonEncode({
    'tag_name': tag,
    'html_url': url,
    'published_at': '2026-12-20T08:00:00Z',
    'assets': [
      for (final file in files) {'name': file.split('/').last, 'state': 'uploaded', 'browser_download_url': file},
    ],
  }),
  200,
);

UpdateChecker checker(FutureOr<http.Response> Function(http.Request) answer, {String installed = '1.0.0'}) =>
    UpdateChecker(
      installedVersion: installed,
      installedBuild: '1',
      client: MockClient((request) async => answer(request)),
    );

void main() {
  test('reads versions with or without a v, a build number or a suffix', () {
    expect(parseVersion('v1.2.0'), [1, 2, 0]);
    expect(parseVersion('V2'), [2]);
    expect(parseVersion(' 1.10 '), [1, 10]);
    expect(parseVersion('1.2.0+15'), [1, 2, 0]);
    expect(parseVersion('1.2.0-beta.3'), [1, 2, 0]);
    for (final text in ['', 'v', 'latest', 'release-1.2', '1..2', '1.2.', '1.2x', '99999999999999999999']) {
      expect(parseVersion(text), isNull, reason: '"$text"');
    }
  });

  test('compares versions number by number', () {
    bool newer(String a, String b) => isNewer(parseVersion(a)!, parseVersion(b)!);
    expect(newer('1.0.1', '1.0.0'), isTrue);
    expect(newer('1.10.0', '1.9.0'), isTrue); // not as text, where "1.10" < "1.9"
    expect(newer('2', '1.9.9'), isTrue);
    expect(newer('1.2', '1.2.0'), isFalse);
    expect(newer('1.2.0', '1.2'), isFalse);
    expect(newer('1.0.0', '1.0.1'), isFalse);
  });

  test('finds a newer release', () async {
    late http.Request sent;
    final updates = checker((request) {
      sent = request;
      return release('v1.1.0');
    });
    await updates.check();
    expect(updates.status, UpdateStatus.available);
    expect(updates.latest!.version, '1.1.0');
    expect(updates.latest!.page, Uri.parse(page));
    expect(updates.latest!.published, DateTime.utc(2026, 12, 20, 8));
    expect(sent.url, latestReleaseApi);
    expect(sent.headers['Accept'], 'application/vnd.github+json');
  });

  test("finds the release's APK, when it is clear which one", () async {
    Future<Uri?> apkIn(List<String> files) async {
      final updates = checker((_) => release('v1.1.0', files: files));
      await updates.check();
      return updates.latest!.apk;
    }

    expect(await apkIn(['$downloads/app-release.apk']), Uri.parse('$downloads/app-release.apk'));
    expect(await apkIn(['$downloads/notes.txt', '$downloads/Calculator-1.1.0.APK']), isNotNull);
    expect(await apkIn([]), isNull);
    expect(await apkIn(['$downloads/app-release.aab', '$downloads/app-release.apk.sha1']), isNull);
    // One for each kind of processor: the user picks one on the release's page
    expect(await apkIn(['$downloads/app-arm64-v8a-release.apk', '$downloads/app-x86_64-release.apk']), isNull);
  });

  test('is up to date on the same version, or on a newer one than the release', () async {
    for (final installed in ['1.1.0', '1.1.0+7', '1.2.0']) {
      final updates = checker((_) => release('v1.1.0'), installed: installed);
      await updates.check();
      expect(updates.status, UpdateStatus.upToDate, reason: installed);
      expect(updates.latest!.version, '1.1.0');
    }
  });

  test('says so while there are no releases', () async {
    final updates = checker((_) => http.Response('{"message":"Not Found"}', 404));
    await updates.check();
    expect(updates.status, UpdateStatus.noReleases);
    expect(updates.latest, isNull);
  });

  test('explains every failure', () async {
    final cases = <String, FutureOr<http.Response> Function(http.Request)>{
      'No internet connection': (_) => throw const SocketException('Failed host lookup: api.github.com'),
      "Couldn't reach GitHub": (_) => throw http.ClientException('Connection reset'),
      'too long to respond': (_) => throw TimeoutException(null),
      'limiting requests': (_) => http.Response('{"message":"API rate limit exceeded"}', 403),
      'an error (503)': (_) => http.Response('', 503),
      "version couldn't be read": (_) => release('nightly'),
      "couldn't be read": (_) => http.Response('<html>', 200),
    };
    for (final MapEntry(key: message, value: answer) in cases.entries) {
      final updates = checker(answer);
      await updates.check();
      expect(updates.status, UpdateStatus.failed, reason: message);
      expect(updates.error, contains(message));
    }
  });

  test('never links outside GitHub', () async {
    for (final url in [
      'https://example.com/a.apk',
      'http://github.com/a.apk',
      'https://github.com.evil.test/a.apk',
      '',
    ]) {
      final updates = checker((_) => release('v1.1.0', url: url, files: [url]));
      await updates.check();
      expect(updates.latest!.page, releasesPage, reason: url);
      expect(updates.latest!.apk, isNull, reason: url);
    }
  });

  test('reads a release whose files are missing or unreadable', () async {
    for (final assets in [
      null,
      'none',
      <Object?>[],
      [null, 'app-release.apk', <String, Object?>{}],
    ]) {
      final updates = checker((_) => http.Response(jsonEncode({'tag_name': 'v1.1.0', 'assets': assets}), 200));
      await updates.check();
      expect(updates.status, UpdateStatus.available, reason: '$assets');
      expect(updates.latest!.apk, isNull, reason: '$assets');
    }
  });

  test('a second tap while checking does not send a second request', () async {
    var requests = 0;
    final updates = checker((_) {
      requests++;
      return release('v1.1.0');
    });
    final first = updates.check();
    expect(updates.status, UpdateStatus.checking);
    await Future.wait([first, updates.check()]);
    expect(requests, 1);

    await updates.check(); // but it can check again afterwards
    expect(requests, 2);
  });
}
