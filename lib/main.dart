import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'app_state.dart';
import 'logic/currency.dart' show storeList, storeRates;
import 'logic/update_checker.dart';
import 'shell/app_shell.dart' show lastPageKey;
import 'theme/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppColors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final (prefs, info) = await (
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {storeList, storeRates, lastPageKey}),
    ),
    PackageInfo.fromPlatform(),
  ).wait;
  final last = prefs.getString(lastPageKey);
  final initial = CalcId.values.where((c) => c.name == last).firstOrNull ?? CalcId.standard;

  runApp(
    CalculatorApp(
      store: PrefsStore(prefs),
      updates: UpdateChecker(installedVersion: info.version, installedBuild: info.buildNumber),
      initial: initial,
    ),
  );
}
