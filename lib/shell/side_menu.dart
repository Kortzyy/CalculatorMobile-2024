// The side menu: Calculators (Standard, Scientific, Programmer, BMI) and
// Converters (Currency, Temperature, Speed, Time), with Check for updates
// below them. The current calculator is the blue pill.
//
// It fills the screen's height. The title and Check for updates stay in
// place; on a short screen the list between them scrolls.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/update_checker.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/sheets.dart';

/// The drawer on phones and small tablets.
class SideMenu extends StatelessWidget {
  const SideMenu({
    super.key,
    required this.current,
    required this.onSelect,
    required this.onCheckUpdates,
    required this.onClose,
  });

  final CalcId current;
  final ValueChanged<CalcId> onSelect;
  final VoidCallback onCheckUpdates;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    // On a narrow phone, leave room beside it to tap it closed
    final width = math.min(Layout.drawerWidth, MediaQuery.sizeOf(context).width * 0.8);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: 'Navigation menu',
      child: Actions(
        // Esc on a hardware keyboard
        actions: {DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => onClose())},
        child: Focus(
          autofocus: true,
          child: Padding(
            padding: EdgeInsets.fromLTRB(Space.sm + padding.left, Space.sm + padding.top, 0, Space.sm + padding.bottom),
            child: SizedBox(
              width: width,
              child: SideMenuPanel(
                current: current,
                onSelect: onSelect,
                onCheckUpdates: onCheckUpdates,
                onClose: onClose,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SideMenuPanel extends StatefulWidget {
  const SideMenuPanel({
    super.key,
    required this.current,
    required this.onSelect,
    required this.onCheckUpdates,
    this.onClose,
  });

  final CalcId current;
  final ValueChanged<CalcId> onSelect;
  final VoidCallback onCheckUpdates;

  /// Shown as a close button when the menu is a drawer.
  final VoidCallback? onClose;

  @override
  State<SideMenuPanel> createState() => _SideMenuPanelState();
}

class _SideMenuPanelState extends State<SideMenuPanel> {
  final _scroll = ScrollController();

  /// The calculator the menu opened on, brought into view on a short screen.
  late final CalcId _openedOn = widget.current;
  final _openedOnKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final item = _openedOnKey.currentContext;
      if (item != null) Scrollable.ensureVisible(item, alignment: 0.5);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<Widget> _group(String label, CalcGroup group) => [
    PickGroupLabel(label),
    for (final id in CalcId.values.where((c) => c.group == group))
      Padding(
        key: id == _openedOn ? _openedOnKey : null,
        padding: const EdgeInsets.only(top: 2),
        child: _MenuItem(
          label: id.title,
          icon: id.icon,
          current: id == widget.current,
          onTap: () => widget.onSelect(id),
        ),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final updates = AppScope.of(context).updates;
    return GlassPanel(
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            _Header(version: updates.installedVersion, onClose: widget.onClose),
            const _Divider(),
            Expanded(
              child: RawScrollbar(
                controller: _scroll,
                thumbVisibility: true, // only drawn when there is more to see
                thumbColor: AppColors.whiteA(0.28),
                thickness: 3,
                radius: const Radius.circular(Radii.full),
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(Space.ms, Space.xs, Space.ms, Space.ms),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ..._group('Calculators', CalcGroup.calculators),
                      const SizedBox(height: Space.sm),
                      ..._group('Converters', CalcGroup.converters),
                    ],
                  ),
                ),
              ),
            ),
            const _Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.ms, vertical: Space.sm),
              child: ListenableBuilder(
                listenable: updates,
                builder: (context, _) {
                  final found = updates.status == UpdateStatus.available ? updates.latest!.version : null;
                  return _MenuItem(
                    label: 'Check for updates',
                    icon: LucidePaths.update,
                    tag: found,
                    semanticLabel: found == null ? null : 'Check for updates, version $found is available',
                    onTap: widget.onCheckUpdates,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The app's logo, name and version, and the close button.
class _Header extends StatelessWidget {
  const _Header({required this.version, required this.onClose});

  final String version;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Space.ms),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF122F78), // the logo's own blue, until it has loaded
              image: const DecorationImage(
                image: AssetImage('assets/logo.png'),
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
              borderRadius: BorderRadius.circular(Radii.md),
              boxShadow: [
                BoxShadow(color: AppColors.glowA(0.55), spreadRadius: 1.5),
                BoxShadow(color: AppColors.glowA(0.3), blurRadius: 14),
              ],
            ),
          ),
          const SizedBox(width: Space.ms),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Calculator',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: TextSizes.lg,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
                Text(
                  'Version $version',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: TextSizes.xs, height: 1.4),
                ),
              ],
            ),
          ),
          if (onClose != null) NeoButton(icon: LucidePaths.x, semanticLabel: 'Close menu', onTap: onClose),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(height: 1, color: AppColors.borderSubtle);
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.current = false,
    this.tag,
    this.semanticLabel,
  });

  final String label;
  final String icon;
  final bool current;

  /// A small blue tag at the end ("1.1.0").
  final String? tag;
  final String? semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: current,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        haptic: true,
        scale: 0.98,
        lift: 0,
        builder: (context, pressed) => AnimatedContainer(
          duration: Motion.state,
          height: Layout.controlHeight,
          padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.md, 0),
          decoration: BoxDecoration(
            color: current
                ? AppColors.accent
                : pressed
                ? AppColors.whiteA(0.08)
                : AppColors.transparent,
            borderRadius: BorderRadius.circular(Radii.full),
            boxShadow: current
                ? const [BoxShadow(color: Color(0xE62F6BEB), offset: Offset(0, 8), blurRadius: 20, spreadRadius: -8)]
                : const [],
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: current ? AppColors.whiteA(0.18) : AppColors.glassChip,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: LucideIcon(icon, size: 18, color: current ? AppColors.onAccent : AppColors.accentText),
                ),
              ),
              const SizedBox(width: Space.ms),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: current ? AppColors.onAccent : AppColors.text,
                    fontSize: TextSizes.md,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (tag != null) SizedBox(height: 22, child: Tag(tag!, onAccent: true)),
            ],
          ),
        ),
      ),
    );
  }
}
