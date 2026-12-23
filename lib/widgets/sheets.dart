// Glass panels that open over the screen: the Details sheet (a bottom sheet
// on phones, a centered dialog on tablets), the History sheet and the
// pickers' lists.

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'controls.dart';
import 'lucide_icon.dart';

/// The glass of a side panel or sheet.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(Radii.xl)),
  });

  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: AppShadows.lg),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.glassPanel,
              borderRadius: borderRadius,
              border: Border.all(color: AppColors.glassEdge),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Handle, title and close button at the top of a panel.
class PanelHead extends StatelessWidget {
  const PanelHead({super.key, required this.title, required this.closeLabel, this.handle = true, this.onClose});

  final String title;
  final String closeLabel;
  final bool handle;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (handle)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.whiteA(0.28), borderRadius: BorderRadius.circular(2)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.ms, Space.sm),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: const TextStyle(color: AppColors.text, fontSize: TextSizes.lg, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              NeoButton(
                icon: LucidePaths.x,
                semanticLabel: closeLabel,
                onTap: onClose ?? () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Opens a bottom sheet over the dimmed screen. [builder] draws the glass,
/// with a [SheetFrame].
Future<T?> showGlassSheet<T>(BuildContext context, {required WidgetBuilder builder, String? barrierLabel}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.transparent,
      barrierColor: AppColors.scrim,
      barrierLabel: barrierLabel,
      elevation: 0,
      builder: builder,
    );

/// Opens a Details sheet: a bottom sheet on phones, a dialog on tablets.
Future<void> showDetailsSheet(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final closeLabel = 'Close ${title.toLowerCase()}';
  if (MediaQuery.sizeOf(context).width >= Breakpoints.tablet) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: closeLabel,
      barrierColor: AppColors.scrim,
      transitionDuration: Motion.drawerIn,
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(parent: animation, curve: Ease.out, reverseCurve: Ease.inCurve);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(curved), child: child),
        );
      },
      pageBuilder: (context, _, _) => SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Material(
                type: MaterialType.transparency,
                child: GlassPanel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PanelHead(title: title, closeLabel: closeLabel, handle: false),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg),
                          child: Builder(builder: builder),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
  return showGlassSheet<void>(
    context,
    barrierLabel: closeLabel,
    builder: (context) => SheetFrame(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelHead(title: title, closeLabel: closeLabel),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg),
              child: Builder(builder: builder),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A bottom sheet's glass, with a margin like the web app's floating sheet.
class SheetFrame extends StatelessWidget {
  const SheetFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(Space.sm, 0, Space.sm, Space.sm + bottom),
      child: GlassPanel(
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

/// Muted paragraph used for intros and notes in Details.
class SheetNote extends StatelessWidget {
  const SheetNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(color: AppColors.textMuted, fontSize: TextSizes.sm, height: 1.5),
  );
}

/// The intro, the list and the note of a Details sheet, 16px apart.
class DetailsBody extends StatelessWidget {
  const DetailsBody({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: Space.md), children[i]],
    ],
  );
}

/// One row of a pick list (units, currencies).
class PickRow extends StatelessWidget {
  const PickRow({super.key, required this.code, required this.name, required this.selected, required this.onTap});

  final String code;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$code, $name',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: 0.99,
        lift: 0,
        builder: (context, pressed) => AnimatedContainer(
          duration: Motion.state,
          constraints: const BoxConstraints(minHeight: Layout.targetMin),
          padding: const EdgeInsets.symmetric(horizontal: Space.ms, vertical: Space.sm),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accentSubtle
                : pressed
                ? AppColors.whiteA(0.1)
                : AppColors.transparent,
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                child: Text(
                  code,
                  style: TextStyle(
                    color: selected ? AppColors.accentText : AppColors.text,
                    fontSize: TextSizes.sm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: TextSizes.sm),
                ),
              ),
              if (selected) const LucideIcon(LucidePaths.check, size: 18, color: AppColors.accentText),
            ],
          ),
        ),
      ),
    );
  }
}

/// "POPULAR", "ALL CURRENCIES".
class PickGroupLabel extends StatelessWidget {
  const PickGroupLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.ms, Space.ms, Space.ms, Space.xs),
    child: Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: AppColors.textMuted,
          fontSize: TextSizes.xs,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.72,
        ),
      ),
    ),
  );
}
