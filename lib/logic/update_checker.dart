// "Check for updates": asks GitHub for this app's newest release and
// compares it with the installed version. It runs only when the user asks.
// https://docs.github.com/en/rest/releases/releases#get-the-latest-release

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api.dart';

const _repository = 'Kortzyy/CalculatorMobile-2024';
final latestReleaseApi = Uri.parse('https://api.github.com/repos/$_repository/releases/latest');
final repositoryPage = Uri.parse('https://github.com/$_repository');
final releasesPage = Uri.parse('https://github.com/$_repository/releases');

/// The numbers in a version: `v1.2.0`, `1.2` and `1.2.0+5` all work. A build
/// number or a suffix like `-beta` is ignored. Null when it isn't a version.
List<int>? parseVersion(String text) {
  final match = RegExp(r'^v?(\d{1,9}(?:\.\d{1,9})*)(?:[-+].*)?$', caseSensitive: false).firstMatch(text.trim());
  return match?[1]!.split('.').map(int.parse).toList();
}

/// Whether version [a] is higher than [b]. Missing parts count as 0, so 1.2 is 1.2.0.
bool isNewer(List<int> a, List<int> b) {
  for (var i = 0; i < a.length || i < b.length; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// [url], if it is on GitHub: nothing GitHub answers may send the user anywhere else.
Uri? _onGitHub(Object? url) {
  final uri = Uri.tryParse('$url');
  return uri != null && uri.isScheme('https') && uri.host == 'github.com' ? uri : null;
}

/// A release on GitHub.
class Release {
  const Release({required this.version, required this.numbers, required this.page, this.apk, this.published});

  /// Reads GitHub's answer. Throws an [ApiError] when it isn't a release with a version.
  factory Release.fromJson(Object? body) {
    final map = body is Map ? body : const {};
    final tag = map['tag_name'];
    final numbers = tag is String ? parseVersion(tag) : null;
    if (tag is! String || numbers == null) throw const ApiError(ApiErrorKind.format);
    final assets = map['assets'];
    final apks = [
      if (assets is List)
        for (final asset in assets)
          if (asset is Map) ?_onGitHub(asset['browser_download_url']),
    ].where((url) => url.path.toLowerCase().endsWith('.apk'));
    return Release(
      version: tag.trim().replaceFirst(RegExp('^v', caseSensitive: false), ''),
      numbers: numbers,
      page: _onGitHub(map['html_url']) ?? releasesPage,
      apk: apks.singleOrNull,
      published: DateTime.tryParse('${map['published_at']}'),
    );
  }

  /// Without the tag's "v": "1.2.0".
  final String version;
  final List<int> numbers;
  final Uri page;

  /// The Android app attached to the release. Null when there is none, or more
  /// than one: only the user can tell which of them fits their phone.
  final Uri? apk;
  final DateTime? published;
}

enum UpdateStatus { idle, checking, upToDate, available, noReleases, failed }

class UpdateChecker extends ChangeNotifier {
  UpdateChecker({required this.installedVersion, required this.installedBuild, http.Client? client})
    : _client = client ?? http.Client();

  /// The version in pubspec.yaml that this app was built with: "1.0.0".
  final String installedVersion;

  /// The build number after that version's "+": "1".
  final String installedBuild;
  final http.Client _client;

  UpdateStatus _status = UpdateStatus.idle;
  UpdateStatus get status => _status;

  /// The newest release, when the last check found one.
  Release? get latest => _latest;
  Release? _latest;

  /// What went wrong, for [UpdateStatus.failed].
  String get error => _error;
  String _error = '';

  Future<void> check() async {
    if (_status == UpdateStatus.checking) return;
    _set(UpdateStatus.checking, latest: _latest);
    try {
      final release = Release.fromJson(
        await fetchJson(
          _client,
          latestReleaseApi,
          headers: const {'Accept': 'application/vnd.github+json', 'X-GitHub-Api-Version': '2026-03-10'},
        ),
      );
      final installed = parseVersion(installedVersion) ?? const [];
      _set(isNewer(release.numbers, installed) ? UpdateStatus.available : UpdateStatus.upToDate, latest: release);
    } on ApiError catch (e) {
      // GitHub answers 404 while a repository has no releases
      e.status == 404 ? _set(UpdateStatus.noReleases) : _set(UpdateStatus.failed, error: _describe(e));
    } on Object {
      _set(UpdateStatus.failed, error: 'Something went wrong while checking for updates.');
    }
  }

  void _set(UpdateStatus status, {Release? latest, String error = ''}) {
    _status = status;
    _latest = latest;
    _error = error;
    notifyListeners();
  }

  static String _describe(ApiError e) => switch (e.kind) {
    ApiErrorKind.offline => 'No internet connection. Check your connection, then try again.',
    ApiErrorKind.network => "Couldn't reach GitHub. It may be down, or your network may be blocking it.",
    ApiErrorKind.timeout => 'GitHub took too long to respond.',
    ApiErrorKind.format || ApiErrorKind.empty => "The newest release's version couldn't be read.",
    // Without an account, GitHub allows 60 requests an hour from one network
    ApiErrorKind.http when e.status == 403 || e.status == 429 =>
      'GitHub is limiting requests from your network right now. Try again in an hour.',
    ApiErrorKind.http => 'GitHub returned an error (${e.status}). Try again later.',
  };
}
