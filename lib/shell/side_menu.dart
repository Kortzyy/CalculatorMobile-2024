// The side menu: Calculators (Standard, Scientific, Programmer, BMI),
// Converters (Currency, Temperature, Speed, Time) and Check for updates.
// The current calculator is the blue pill.

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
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
    return Padding(
      padding: EdgeInsets.fromLTRB(Space.sm + padding.left, Space.sm + padding.top, 0, Space.sm + padding.bottom),
      child: SizedBox(
        width: Layout.sidebarWidth,
        child: SideMenuPanel(current: current, onSelect: onSelect, onCheckUpdates: onCheckUpdates, onClose: onClose),
      ),
    );
  }
}

class SideMenuPanel extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return GlassPanel(
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.ms),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(Radii.md),
                      boxShadow: [
                        BoxShadow(color: AppColors.glowA(0.55), spreadRadius: 1.5),
                        BoxShadow(color: AppColors.glowA(0.3), blurRadius: 14),
                      ],
                    ),
                    child: const Center(child: LucideIcon(LucidePaths.calculator, color: AppColors.onAccent)),
                  ),
                  const SizedBox(width: Space.ms),
                  const Expanded(
                    child: Text(
                      'Calculator',
                      style: TextStyle(color: AppColors.text, fontSize: TextSizes.lg, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (onClose != null) NeoButton(icon: LucidePaths.x, semanticLabel: 'Close menu', onTap: onClose),
                ],
              ),
              const SizedBox(height: Space.md),
              _Section(label: 'Calculators', group: CalcGroup.calculators, current: current, onSelect: onSelect),
              const SizedBox(height: Space.md),
              _Section(label: 'Converters', group: CalcGroup.converters, current: current, onSelect: onSelect),
              const SizedBox(height: Space.md),
              const PickGroupLabel('App'),
              const SizedBox(height: 2),
              _MenuItem(label: 'Check for updates', icon: LucidePaths.update, onTap: onCheckUpdates),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.group, required this.current, required this.onSelect});

  final String label;
  final CalcGroup group;
  final CalcId current;
  final ValueChanged<CalcId> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickGroupLabel(label),
        for (final id in CalcId.values.where((c) => c.group == group))
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: _MenuItem(label: id.title, icon: id.icon, current: id == current, onTap: () => onSelect(id)),
          ),
      ],
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.label, required this.icon, required this.onTap, this.current = false});

  final String label;
  final String icon;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = current ? AppColors.onAccent : AppColors.textMuted;
    return Semantics(
      button: true,
      selected: current,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        lift: 0,
        builder: (context, pressed) => AnimatedContainer(
          duration: Motion.state,
          height: Layout.targetMin,
          padding: const EdgeInsets.symmetric(horizontal: Space.md),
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
              LucideIcon(icon, color: fg),
              const SizedBox(width: Space.ms),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: TextSizes.md, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
