// The app's name, the calculators it offers, their History, and what is
// shared between screens.

import 'package:flutter/widgets.dart';

import 'logic/history_entry.dart';
import 'logic/key_value_store.dart';
import 'logic/update_checker.dart';
import 'widgets/lucide_icon.dart';

/// The app's name, as the app itself shows it. The name under its icon is in
/// AndroidManifest.xml (android:label) and Info.plist (CFBundleDisplayName).
const appName = 'CalUno';

enum CalcGroup { calculators, converters }

enum CalcId {
  standard('Standard', LucidePaths.calculator, CalcGroup.calculators, _calcEmpty),
  scientific('Scientific', LucidePaths.sigma, CalcGroup.calculators, _calcEmpty),
  programmer('Programmer', LucidePaths.code, CalcGroup.calculators, _calcEmpty),
  bmi('BMI', LucidePaths.scale, CalcGroup.calculators, 'Your BMI results will show up here. Select one to copy it.'),
  currency('Currency', LucidePaths.coins, CalcGroup.converters, _convEmpty),
  temperature('Temperature', LucidePaths.thermometer, CalcGroup.converters, _convEmpty),
  speed('Speed', LucidePaths.gauge, CalcGroup.converters, _convEmpty),
  time('Time', LucidePaths.timer, CalcGroup.converters, _convEmpty);

  const CalcId(this.title, this.icon, this.group, this.emptyText);
  final String title;
  final String icon;
  final CalcGroup group;

  /// The History panel's empty state.
  final String emptyText;

  String get historyLabel => this == bmi
      ? 'BMI history'
      : group == CalcGroup.calculators
      ? 'Calculation history'
      : 'Conversion history';
}

const _calcEmpty = 'Your calculations will show up here. Select one to copy its result.';
const _convEmpty = 'Your conversions will show up here. Select one to copy its result.';

/// Each calculator's History, newest first. It lasts while the app is open,
/// like the web app's History lasts while its page is open.
class HistoryStore extends ChangeNotifier {
  final Map<CalcId, List<HistoryEntry>> _lists = {};

  List<HistoryEntry> of(CalcId id) => List.unmodifiable(_lists[id] ?? const <HistoryEntry>[]);

  void add(CalcId id, HistoryEntry entry) {
    (_lists[id] ??= []).insert(0, entry);
    notifyListeners();
  }

  /// Converters log on Enter and when leaving the box: skip a repeat of the
  /// newest entry.
  void addUnique(CalcId id, HistoryEntry? entry) {
    if (entry == null) return;
    final list = _lists[id];
    if (list != null && list.isNotEmpty && list.first == entry) return;
    add(id, entry);
  }

  void clear(CalcId id) {
    _lists[id]?.clear();
    notifyListeners();
  }
}

/// Shared services for every screen.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.history, required this.store, required this.updates, required super.child});

  final HistoryStore history;

  /// Device storage (the currency list and rates, the last screen).
  final KeyValueStore store;
  final UpdateChecker updates;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      history != oldWidget.history || store != oldWidget.store || updates != oldWidget.updates;
}
