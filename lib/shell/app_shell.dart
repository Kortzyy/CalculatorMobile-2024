// The app shell, the same on every calculator: a top bar with the Menu
// button, the title and the History button; the side menu; and History.
//
// Phones: the menu is a left drawer and History a bottom sheet.
// Tablets from 768 px wide: History is a right drawer.
// From 1024 px wide: the menu stays open as a sidebar.
// From 1280 px wide: History docks as a right column.

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/unit_converter.dart' show speedUnits, timeUnits;
import '../pages/bmi_page.dart';
import '../pages/currency_page.dart';
import '../pages/programmer_page.dart';
import '../pages/standard_page.dart';
import '../pages/temperature_page.dart';
import '../pages/unit_converter_page.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/painters.dart';
import '../widgets/sheets.dart';
import 'about_sheet.dart';
import 'history_panel.dart';
import 'side_menu.dart';
import 'update_sheet.dart';

const lastPageKey = 'calculator.lastPage';

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.initial = CalcId.standard});

  final CalcId initial;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late CalcId _current = widget.initial;

  /// Screens are built the first time they are opened, then kept, so each
  /// calculator keeps what you typed while you visit the others.
  late final Set<CalcId> _built = {_current};

  bool _historySheetOpen = false;
  bool _historyDrawerOpen = false;
  bool _historyDocked = true;

  void _closeMenu() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) Navigator.of(context).pop();
  }

  void _select(CalcId id) {
    _closeMenu();
    if (id == _current) return;
    setState(() {
      _current = id;
      _built.add(id);
    });
    AppScope.of(context).store.write(lastPageKey, id.name);
  }

  void _checkForUpdates() {
    _closeMenu();
    showUpdateSheet(context);
  }

  void _showAbout() {
    _closeMenu();
    showAboutSheet(context);
  }

  Future<void> _toggleHistory(double width) async {
    if (width >= Breakpoints.docked) {
      setState(() => _historyDocked = !_historyDocked);
      return;
    }
    if (width >= Breakpoints.tablet) {
      _scaffoldKey.currentState?.openEndDrawer();
      return;
    }
    setState(() => _historySheetOpen = true);
    final calc = _current;
    await showGlassSheet<void>(
      context,
      barrierLabel: 'Close history',
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: SheetFrame(
          child: HistoryPanel(calc: calc, onClose: () => Navigator.of(context).pop()),
        ),
      ),
    );
    if (mounted) setState(() => _historySheetOpen = false);
  }

  Widget _page(CalcId id) => switch (id) {
    CalcId.standard => const StandardPage(scientific: false),
    CalcId.scientific => const StandardPage(scientific: true),
    CalcId.programmer => const ProgrammerPage(),
    CalcId.bmi => const BmiPage(),
    CalcId.currency => const CurrencyPage(),
    CalcId.temperature => const TemperaturePage(),
    CalcId.speed => const UnitConverterPage(calc: CalcId.speed, units: speedUnits, label: 'Speed'),
    CalcId.time => const UnitConverterPage(calc: CalcId.time, units: timeUnits, label: 'Duration'),
  };

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final sidebar = width >= Breakpoints.sidebar;
    final docked = width >= Breakpoints.docked && _historyDocked;
    final historyActive = _historySheetOpen || _historyDrawerOpen || docked;
    final shortBar = size.height < 640 || (size.width > size.height && size.height < 430);

    final pages = IndexedStack(
      index: _current.index,
      sizing: StackFit.expand,
      children: [
        for (final id in CalcId.values)
          _built.contains(id) ? TickerMode(enabled: id == _current, child: _page(id)) : const SizedBox.shrink(),
      ],
    );

    final main = Column(
      children: [
        _TopBar(
          title: _current.title,
          showMenu: !sidebar,
          historyActive: historyActive,
          height: shortBar ? 52 : 56,
          onMenu: () => _scaffoldKey.currentState?.openDrawer(),
          onHistory: () => _toggleHistory(width),
        ),
        Expanded(child: pages),
      ],
    );

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.transparent,
      drawerScrimColor: AppColors.scrim,
      onEndDrawerChanged: (open) => setState(() => _historyDrawerOpen = open),
      drawer: sidebar
          ? null
          : SideMenu(
              current: _current,
              onSelect: _select,
              onCheckUpdates: _checkForUpdates,
              onAbout: _showAbout,
              onClose: _closeMenu,
            ),
      endDrawer: width >= Breakpoints.tablet && width < Breakpoints.docked
          ? Padding(
              padding: EdgeInsets.fromLTRB(0, Space.sm + MediaQuery.paddingOf(context).top, Space.sm, Space.sm),
              child: SizedBox(
                width: Layout.historyWidth,
                child: GlassPanel(
                  child: HistoryPanel(calc: _current, handle: false, onClose: () => Navigator.of(context).pop()),
                ),
              ),
            )
          : null,
      body: CustomPaint(
        painter: const BackdropPainter(),
        child: SafeArea(
          bottom: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (sidebar)
                Padding(
                  padding: const EdgeInsets.all(Space.sm),
                  child: SizedBox(
                    width: Layout.sidebarWidth,
                    child: SideMenuPanel(
                      current: _current,
                      onSelect: _select,
                      onCheckUpdates: _checkForUpdates,
                      onAbout: _showAbout,
                    ),
                  ),
                ),
              Expanded(child: main),
              if (docked)
                Padding(
                  padding: const EdgeInsets.all(Space.sm),
                  child: SizedBox(
                    width: Layout.historyWidth,
                    child: GlassPanel(
                      child: HistoryPanel(
                        calc: _current,
                        handle: false,
                        onClose: () => setState(() => _historyDocked = false),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.showMenu,
    required this.historyActive,
    required this.height,
    required this.onMenu,
    required this.onHistory,
  });

  final String title;
  final bool showMenu;
  final bool historyActive;
  final double height;
  final VoidCallback onMenu;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.ms),
        child: Row(
          children: [
            if (showMenu) ...[
              NeoButton(icon: LucidePaths.menu, semanticLabel: 'Menu', onTap: onMenu),
              const SizedBox(width: Space.ms),
            ],
            Expanded(
              // The title opens the menu too: a bigger target than the button alone
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: showMenu ? onMenu : null,
                child: Container(
                  height: Layout.targetMin,
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: TextSizes.lg,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Space.ms),
            NeoButton(
              label: 'History',
              icon: LucidePaths.history,
              style: historyActive ? ButtonStyleKind.accent : ButtonStyleKind.glass,
              padding: 14,
              onTap: onHistory,
            ),
          ],
        ),
      ),
    );
  }
}
