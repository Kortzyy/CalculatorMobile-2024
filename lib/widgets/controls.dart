// Neo-Tactile controls: the glass card, keys, segmented controls, choices,
// pickers, buttons, text fields and small parts shared by every screen.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'lucide_icon.dart';
import 'painters.dart';

// ── Surfaces ──

/// The one glass card per screen.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = 14, this.halo = false});

  final Widget child;
  final double padding;
  final bool halo;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: GlassCardPainter(halo: halo),
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    );
  }
}

/// A sunken surface (screen, list, tray).
class InsetBox extends StatelessWidget {
  const InsetBox({
    super.key,
    required this.child,
    this.radius = Radii.lg,
    this.padding = EdgeInsets.zero,
    this.fill = AppColors.inset,
    this.glowCorner = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final Color fill;
  final bool glowCorner;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: InsetPainter(radius: radius, fill: fill, glowCorner: glowCorner),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// The app's logo, with the cyan ring and glow.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size, required this.radius});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF122F78), // the logo's own blue, until it has loaded
        image: const DecorationImage(
          image: AssetImage('assets/logo.png'),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(color: AppColors.glowA(0.55), spreadRadius: 1.5),
          BoxShadow(color: AppColors.glowA(0.3), blurRadius: 14),
        ],
      ),
    );
  }
}

// ── Press feedback ──

/// Tracks the pressed state of a control and calls [builder] with it.
/// Tapping calls [onTap]; a disabled control (null [onTap]) ignores touches.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.builder,
    this.onTap,
    this.haptic = false,
    this.scale = 0.97,
    this.lift = 1,
    this.duration = Motion.press,
  });

  final Widget Function(BuildContext context, bool pressed) builder;
  final VoidCallback? onTap;
  final bool haptic;
  final double scale;
  final double lift;
  final Duration duration;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final pressed = enabled && _pressed;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      onTap: enabled
          ? () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            }
          : null,
      child: AnimatedScale(
        scale: pressed ? widget.scale : 1,
        duration: widget.duration,
        curve: Ease.out,
        child: AnimatedSlide(
          offset: Offset(0, pressed ? widget.lift / 100 : 0),
          duration: widget.duration,
          curve: Ease.out,
          child: widget.builder(context, pressed),
        ),
      ),
    );
  }
}

// ── Keys ──

enum KeyKind {
  /// Light pill, ink text: digits.
  digit,

  /// Blue-tinted pill, blue glyph: operators and delete.
  fn,

  /// Gray glass pill, white text: functions and bitwise.
  alt,

  /// Light pill, red text: clear.
  danger,

  /// Blue pill, white glyph, cyan ring and glow: equals.
  eq,
}

class NeoKey extends StatelessWidget {
  const NeoKey({
    super.key,
    required this.kind,
    this.label,
    this.icon,
    this.semanticLabel,
    this.onTap,
    this.fontSize,
    this.enabled = true,
    this.iconSize = 24,
  });

  final KeyKind kind;
  final double iconSize;
  final String? label;
  final String? icon;
  final String? semanticLabel;
  final VoidCallback? onTap;
  final double? fontSize;
  final bool enabled;

  double get _defaultSize => switch (kind) {
    KeyKind.digit || KeyKind.eq => 22,
    KeyKind.fn => TextSizes.xl,
    KeyKind.alt => TextSizes.md,
    KeyKind.danger => TextSizes.lg,
  };

  @override
  Widget build(BuildContext context) {
    final active = enabled && onTap != null;
    return Semantics(
      button: true,
      enabled: active,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Pressable(
        onTap: active ? onTap : null,
        haptic: true,
        duration: Motion.key,
        builder: (context, pressed) {
          final Color fg;
          final Gradient? gradient;
          final List<BoxShadow> shadows;
          Color? ring;
          var highlight = 0.9;
          if (!enabled) {
            fg = AppColors.text.withValues(alpha: 0.4);
            gradient = null;
            shadows = const [];
            ring = AppColors.whiteA(0.1);
          } else {
            switch (kind) {
              case KeyKind.digit:
                fg = AppColors.ink;
                gradient = AppGradients.pill;
                shadows = pressed ? AppShadows.pillPressed : AppShadows.pill;
              case KeyKind.danger:
                fg = AppColors.dangerInk;
                gradient = AppGradients.pill;
                shadows = pressed ? AppShadows.pillPressed : AppShadows.pill;
              case KeyKind.fn:
                fg = AppColors.accentInk;
                gradient = AppGradients.pillTint;
                shadows = pressed ? AppShadows.pillPressed : AppShadows.pill;
              case KeyKind.alt:
                fg = AppColors.text;
                gradient = AppGradients.pillGray;
                shadows = pressed ? const [] : AppShadows.gray;
                ring = AppColors.whiteA(0.14);
                highlight = 0.22;
              case KeyKind.eq:
                fg = AppColors.onAccent;
                gradient = AppGradients.accent;
                shadows = pressed ? AppShadows.accentRingPressed : AppShadows.accentRing;
                highlight = 0.28;
            }
          }
          final size = fontSize ?? _defaultSize;
          return AnimatedContainer(
            duration: Motion.key,
            curve: Ease.out,
            decoration: BoxDecoration(
              gradient: gradient,
              color: gradient == null ? AppColors.whiteA(0.05) : null,
              borderRadius: BorderRadius.circular(Radii.full),
              boxShadow: shadows,
            ),
            child: CustomPaint(
              foregroundPainter: PillEdgePainter(
                radius: Radii.full,
                pressed: pressed && enabled,
                highlight: highlight,
                ring: ring,
              ),
              child: Center(
                child: icon != null
                    ? LucideIcon(icon!, size: iconSize, color: fg)
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.xs),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label ?? '',
                            maxLines: 1,
                            style: TextStyle(
                              color: fg,
                              fontSize: size,
                              fontWeight: kind == KeyKind.danger ? FontWeight.w600 : FontWeight.w500,
                              height: 1,
                              fontFeatures: Fonts.tabular,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Two-state controls ──

/// A dark track with joined segments; the pressed one is blue with the cyan ring.
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    required this.labelOf,
    this.height = Layout.targetMin,
    this.padding = Space.xs,
    this.semanticsLabel,
  });

  final List<T> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final String Function(T) labelOf;
  final double height;
  final double padding;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: CustomPaint(
        painter: const InsetPainter(radius: Radii.full, fill: AppColors.insetStrong),
        child: Padding(
          padding: EdgeInsets.all(padding),
          child: Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(width: Space.xs),
                Expanded(
                  child: _Segment(
                    label: labelOf(options[i]),
                    selected: options[i] == selected,
                    height: height,
                    onTap: () => onChanged(options[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.label, required this.selected, required this.height, required this.onTap});

  final String label;
  final bool selected;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        lift: 0,
        builder: (context, pressed) => AnimatedContainer(
          duration: Motion.state,
          curve: Ease.out,
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : (pressed ? AppColors.whiteA(0.08) : AppColors.transparent),
            borderRadius: BorderRadius.circular(Radii.full),
            boxShadow: selected ? AppShadows.selected : const [],
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: selected ? AppColors.onAccent : AppColors.textMuted,
              fontSize: TextSizes.sm,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.28,
            ),
          ),
        ),
      ),
    );
  }
}

/// A light pill that is one choice of a set (unit radios). The checked one is
/// blue with the cyan ring and a heavier label.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.symbol,
    required this.name,
    required this.selected,
    required this.onTap,
    this.inline = false,
    this.height = 52,
  });

  final String symbol;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  /// Symbol and name side by side in a full pill (BMI units).
  final bool inline;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onAccent : AppColors.ink;
    final nameColor = selected ? AppColors.onAccent : AppColors.inkMuted;
    final radius = inline ? Radii.full : Radii.lg;
    final symbolText = Text(
      symbol,
      maxLines: 1,
      style: TextStyle(color: fg, fontSize: TextSizes.md, fontWeight: FontWeight.w600, height: 1.3),
    );
    final nameText = Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: nameColor, fontSize: TextSizes.xs, height: 1.35),
    );
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '$symbol, $name',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        lift: 0,
        builder: (context, pressed) => AnimatedContainer(
          duration: Motion.state,
          curve: Ease.out,
          constraints: BoxConstraints(minHeight: height),
          padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: 6),
          decoration: BoxDecoration(
            gradient: selected ? null : AppGradients.pill,
            color: selected ? AppColors.accent : null,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: selected
                ? AppShadows.selected
                : pressed
                ? AppShadows.pillPressed
                : AppShadows.pill,
          ),
          child: CustomPaint(
            foregroundPainter: selected ? null : PillEdgePainter(radius: radius, pressed: pressed),
            child: Center(
              child: inline
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        symbolText,
                        const SizedBox(width: Space.sm),
                        Flexible(child: nameText),
                      ],
                    )
                  : Column(mainAxisSize: MainAxisSize.min, children: [symbolText, const SizedBox(height: 1), nameText]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A light pill that opens a list: the short unit in bold, its name below.
class PickerBox extends StatelessWidget {
  const PickerBox({
    super.key,
    required this.symbol,
    required this.name,
    required this.onTap,
    required this.semanticLabel,
  });

  final String symbol;
  final String name;

  /// Null while the list is loading.
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        builder: (context, pressed) => AnimatedContainer(
          duration: Motion.press,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.ms, Space.sm),
          decoration: BoxDecoration(
            gradient: AppGradients.pill,
            borderRadius: BorderRadius.circular(Radii.lg),
            boxShadow: pressed ? AppShadows.pillPressed : AppShadows.pill,
          ),
          child: CustomPaint(
            foregroundPainter: PillEdgePainter(radius: Radii.lg, pressed: pressed),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        symbol,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: TextSizes.md,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.inkMuted, fontSize: TextSizes.xs, height: 1.35),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const LucideIcon(LucidePaths.chevronDown, size: 18, color: AppColors.accentInk),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Buttons ──

enum ButtonStyleKind {
  /// Glass chip with a faint edge.
  glass,

  /// Light pill.
  light,

  /// Blue: active (History open).
  accent,

  /// Glass chip with danger text (Clear History).
  danger,
}

class NeoButton extends StatelessWidget {
  const NeoButton({
    super.key,
    this.label,
    this.icon,
    this.iconColor,
    this.onTap,
    this.style = ButtonStyleKind.glass,
    this.height = Layout.targetMin,
    this.expand = false,
    this.semanticLabel,
    this.iconWidget,
    this.padding = 18,
  });

  final String? label;
  final String? icon;
  final Color? iconColor;
  final Widget? iconWidget;
  final VoidCallback? onTap;
  final ButtonStyleKind style;
  final double height;
  final bool expand;
  final String? semanticLabel;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final (Color fg, Gradient? gradient, Color? color, Border? border, List<BoxShadow> shadow) = switch (style) {
      ButtonStyleKind.glass => (
        AppColors.text,
        null,
        AppColors.glassChip,
        Border.all(color: AppColors.glassEdge),
        const <BoxShadow>[],
      ),
      ButtonStyleKind.danger => (
        AppColors.danger,
        null,
        AppColors.glassChip,
        Border.all(color: AppColors.glassEdge),
        const <BoxShadow>[],
      ),
      ButtonStyleKind.light => (AppColors.ink, AppGradients.pill, null, null, AppShadows.pill),
      ButtonStyleKind.accent => (
        AppColors.onAccent,
        null,
        AppColors.accent,
        null,
        const [BoxShadow(color: Color(0xCC2F6BEB), offset: Offset(0, 6), blurRadius: 18, spreadRadius: -6)],
      ),
    };
    final hasLabel = label != null;
    final iconChild = iconWidget ?? (icon != null ? LucideIcon(icon!, size: 20, color: iconColor ?? fg) : null);
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Pressable(
          onTap: onTap,
          builder: (context, pressed) => AnimatedContainer(
            duration: Motion.state,
            curve: Ease.out,
            height: height,
            width: hasLabel ? null : height,
            padding: EdgeInsets.symmetric(horizontal: hasLabel ? padding : 0),
            decoration: BoxDecoration(
              gradient: gradient,
              color: pressed && color != null ? Color.alphaBlend(AppColors.whiteA(0.1), color) : color,
              border: border,
              borderRadius: BorderRadius.circular(Radii.full),
              boxShadow: style == ButtonStyleKind.light && pressed ? AppShadows.pillPressed : shadow,
            ),
            child: CustomPaint(
              foregroundPainter: style == ButtonStyleKind.light
                  ? PillEdgePainter(radius: Radii.full, pressed: pressed)
                  : null,
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ?iconChild,
                  if (iconChild != null && hasLabel) const SizedBox(width: Space.sm),
                  if (hasLabel)
                    Flexible(
                      // A label too long for the button shrinks: "Download version 1.10.0" must not lose its number
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label!,
                          maxLines: 1,
                          style: TextStyle(color: fg, fontSize: TextSizes.md, fontWeight: FontWeight.w500, height: 1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The 44px light round Swap button.
class SwapButton extends StatelessWidget {
  const SwapButton({super.key, required this.vertical, required this.onTap, required this.semanticLabel});

  final bool vertical;
  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => NeoButton(
    style: ButtonStyleKind.light,
    icon: vertical ? LucidePaths.swapV : LucidePaths.swapH,
    iconColor: AppColors.accentInk,
    onTap: onTap,
    semanticLabel: semanticLabel,
  );
}

// ── Form parts ──

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: Space.xs),
    child: Text(
      text,
      style: const TextStyle(
        color: AppColors.textMuted,
        fontSize: TextSizes.sm,
        fontWeight: FontWeight.w500,
        height: 1.2,
      ),
    ),
  );
}

/// The line under a field: a hint, or an error with an alert icon. Its line
/// is always reserved, so an error does not move the card.
class FieldMessage extends StatelessWidget {
  const FieldMessage(this.text, {super.key, this.isError = false});
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.danger : AppColors.textMuted;
    return Semantics(
      liveRegion: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 18),
        child: Padding(
          padding: const EdgeInsets.only(left: Space.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isError && text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 1, right: Space.xs),
                  child: LucideIcon(LucidePaths.alert, size: 16, color: color),
                ),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: color, fontSize: TextSizes.sm, height: 18 / 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dark pill text box with a real 1px edge and the unit inside on the right.
class NeoTextField extends StatefulWidget {
  const NeoTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.suffix,
    this.placeholder,
    this.semanticLabel,
    this.isError = false,
    this.onChanged,
    this.onSubmitted,
    this.allowNegative = false,
    this.maxLength = 24,
    this.textInputAction = TextInputAction.done,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? suffix;
  final String? placeholder;
  final String? semanticLabel;
  final bool isError;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool allowNegative;
  final int maxLength;
  final TextInputAction textInputAction;

  @override
  State<NeoTextField> createState() => _NeoTextFieldState();
}

class _NeoTextFieldState extends State<NeoTextField> {
  FocusNode? _ownFocus;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(NeoTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocus)?.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _ownFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final edge = widget.isError
        ? AppColors.danger
        : _focus.hasFocus
        ? AppColors.glow
        : AppColors.borderControl;
    return CustomPaint(
      painter: InsetPainter(
        radius: Radii.full,
        fill: AppColors.inset,
        border: edge,
        shadowBlur: 6,
        shadowOpacity: 0.35,
      ),
      child: SizedBox(
        height: Layout.controlHeight,
        child: Row(
          children: [
            const SizedBox(width: 20),
            Expanded(
              child: Semantics(
                label: widget.semanticLabel,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  textInputAction: widget.textInputAction,
                  keyboardType: TextInputType.numberWithOptions(decimal: true, signed: widget.allowNegative),
                  inputFormatters: [LengthLimitingTextInputFormatter(widget.maxLength)],
                  autocorrect: false,
                  enableSuggestions: false,
                  cursorColor: AppColors.glow,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: TextSizes.lg,
                    height: 1.2,
                    fontFeatures: Fonts.tabular,
                  ),
                  decoration: InputDecoration.collapsed(
                    hintText: widget.placeholder,
                    hintStyle: const TextStyle(color: AppColors.textPlaceholder, fontSize: TextSizes.lg),
                  ),
                ),
              ),
            ),
            if (widget.suffix != null)
              ExcludeSemantics(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 64),
                  child: Padding(
                    padding: const EdgeInsets.only(left: Space.sm),
                    child: Text(
                      widget.suffix!,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: TextSizes.md),
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 20),
          ],
        ),
      ),
    );
  }
}

/// A small text tag ("From", "To", "Your BMI").
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.onAccent = false});
  final String text;
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: Space.sm),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: onAccent ? AppColors.accent : AppColors.whiteA(0.12),
        borderRadius: BorderRadius.circular(Radii.full),
      ),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.text, fontSize: TextSizes.xs, fontWeight: FontWeight.w600, height: 1),
      ),
    );
  }
}

/// A list of label · value rows on a sunken surface (Details sheets).
class InfoList extends StatelessWidget {
  const InfoList({super.key, required this.rows, this.dense = false});
  final List<InfoRow> rows;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final previousHighlighted = i > 0 && rows[i - 1].highlighted;
      if (i > 0) {
        children.add(
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: Space.ms),
            color: row.highlighted || previousHighlighted ? AppColors.transparent : AppColors.borderSubtle,
          ),
        );
      }
      children.add(row.build(dense));
    }
    return InsetBox(
      radius: Radii.lg,
      // Rows have their own 12px sides, so a highlighted row's tint reaches 4px from the edge
      padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class InfoRow {
  const InfoRow({
    required this.label,
    required this.value,
    this.tag = '',
    this.highlighted = false,
    this.dot,
    this.valueWidget,
    this.nowrapValue = false,
  });

  final String label;
  final String value;
  final String tag;

  /// The target unit or your BMI category: a tinted row with a blue value.
  final bool highlighted;

  /// A colored dot before the label (BMI categories).
  final Color? dot;
  final Widget? valueWidget;

  /// Keep the value on one line and let the label wrap instead.
  final bool nowrapValue;

  Widget build(bool dense) {
    final labelColor = highlighted ? AppColors.text : AppColors.textMuted;
    final valueStyle = TextStyle(
      color: highlighted && dot == null ? AppColors.accentText : AppColors.text,
      fontSize: TextSizes.sm,
      fontWeight: highlighted && dot == null ? FontWeight.w600 : FontWeight.w400,
      fontFeatures: Fonts.tabular,
    );
    final labelPart = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.sm,
      runSpacing: Space.xs,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: Space.sm),
            ],
            Flexible(
              child: Text(
                label,
                style: TextStyle(color: labelColor, fontSize: TextSizes.sm),
              ),
            ),
          ],
        ),
        if (tag.isNotEmpty) Tag(tag, onAccent: highlighted),
      ],
    );
    final valuePart = valueWidget ?? Text(value, textAlign: TextAlign.right, softWrap: !nowrapValue, style: valueStyle);
    return Container(
      constraints: BoxConstraints(minHeight: dense ? 30 : 36),
      padding: EdgeInsets.symmetric(horizontal: Space.ms, vertical: dense ? 5 : 6),
      decoration: highlighted
          ? BoxDecoration(color: AppColors.accentSubtle, borderRadius: BorderRadius.circular(Radii.md))
          : null,
      child: Row(
        children: nowrapValue
            ? [Expanded(child: labelPart), const SizedBox(width: Space.ms), valuePart]
            : [labelPart, const SizedBox(width: Space.ms), Expanded(child: valuePart)],
      ),
    );
  }
}

/// The small cyan loading ring.
class LoadingRing extends StatefulWidget {
  const LoadingRing({super.key, this.size = 18});
  final double size;

  @override
  State<LoadingRing> createState() => _LoadingRingState();
}

class _LoadingRingState extends State<LoadingRing> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion: a still ring
    if (MediaQuery.disableAnimationsOf(context)) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _spin,
      child: CustomPaint(size: Size.square(widget.size), painter: _RingPainter()),
    );
  }
}

class _RingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1);
    canvas.drawCircle(
      rect.center,
      rect.width / 2,
      Paint()
        ..color = AppColors.glowA(0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 5),
    );
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.glowA(0.22),
    );
    canvas.drawArc(
      rect,
      -math.pi * 0.75,
      math.pi / 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.glow,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => false;
}

/// A pulsing gray bar where a value is loading.
class SkeletonBar extends StatefulWidget {
  const SkeletonBar({super.key, required this.width, required this.height});
  final double width;
  final double height;

  @override
  State<SkeletonBar> createState() => _SkeletonBarState();
}

class _SkeletonBarState extends State<SkeletonBar> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    lowerBound: 0.45,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _pulse,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: AppColors.whiteA(0.14), borderRadius: BorderRadius.circular(Radii.sm)),
      ),
    );
  }
}
