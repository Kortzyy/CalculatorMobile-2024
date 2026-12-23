import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'logic/key_value_store.dart';
import 'logic/update_checker.dart';
import 'shell/app_shell.dart';
import 'theme/tokens.dart';

/// Device storage through shared_preferences. Reads are synchronous from
/// the copy loaded at start-up.
class PrefsStore implements KeyValueStore {
  PrefsStore(this._prefs);
  final SharedPreferencesWithCache _prefs;

  @override
  String? read(String key) => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) => _prefs.setString(key, value);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: Fonts.sans,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.glow,
      surface: AppColors.bg,
      onSurface: AppColors.text,
      error: AppColors.danger,
    ),
    scaffoldBackgroundColor: AppColors.bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: AppColors.transparent,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.glow,
      selectionColor: AppColors.accentA(0.45),
      selectionHandleColor: AppColors.glow,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text, fontFamily: Fonts.sans),
  );
}

class CalculatorApp extends StatefulWidget {
  const CalculatorApp({super.key, required this.store, required this.updates, this.initial = CalcId.standard});

  final KeyValueStore store;
  final UpdateChecker updates;
  final CalcId initial;

  @override
  State<CalculatorApp> createState() => _CalculatorAppState();
}

class _CalculatorAppState extends State<CalculatorApp> {
  final _history = HistoryStore();

  @override
  void dispose() {
    _history.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      history: _history,
      store: widget.store,
      updates: widget.updates,
      child: MaterialApp(
        title: 'Calculator',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        color: AppColors.bg,
        // Large system text sizes are followed up to 1.3×: past that, the
        // fixed keypad can't fit on one screen
        builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
        home: AppShell(initial: widget.initial),
      ),
    );
  }
}
