import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'app_state.dart';
import 'logic/currency.dart' show storeList, storeRates;
import 'shell/app_shell.dart' show lastPageKey;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0x00000000),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final prefs = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {storeList, storeRates, lastPageKey}),
  );
  final last = prefs.getString(lastPageKey);
  final initial = CalcId.values.where((c) => c.name == last).firstOrNull ?? CalcId.standard;

  runApp(CalculatorApp(store: PrefsStore(prefs), initial: initial));
}
