// What every calculator screen shares: the glass card sized to the screen,
// the key grid, and hardware-keyboard support.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../widgets/controls.dart';

/// The space inside the card, and how the screen is shaped.
class CardMetrics {
  const CardMetrics({required this.width, required this.height, required this.landscape, required this.tablet});

  /// Inside the card's padding.
  final double width;
  final double height;

  /// A phone on its side: the screen goes beside the keys or the form.
  final bool landscape;
  final bool tablet;
}

/// Places the one glass card: it fills a phone's screen under the top bar
/// and floats, 460 px wide, on a tablet.
class CardFrame extends StatelessWidget {
  const CardFrame({super.key, required this.builder, this.padding = 14, this.compactPadding = 10});

  final Widget Function(BuildContext context, CardMetrics metrics) builder;
  final double padding;

  /// Padding on short screens.
  final double compactPadding;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final screen = MediaQuery.sizeOf(context);
          final landscape = screen.width > screen.height && size.height < 520 && size.width >= 560;
          final tablet = !landscape && screen.shortestSide >= 600 && size.width >= 700;

          final double cardWidth;
          final double cardHeight;
          final double pad;
          final EdgeInsets margin;
          if (tablet) {
            cardWidth = math.min(size.width - 2 * Space.lg, Layout.cardWidth);
            cardHeight = math.min(size.height - 2 * Space.lg, Layout.cardHeight);
            pad = cardHeight < 640 ? 16 : 22;
            margin = EdgeInsets.zero;
          } else {
            margin = const EdgeInsets.fromLTRB(Space.sm, Space.xs, Space.sm, Space.sm);
            cardWidth = landscape
                ? size.width - margin.horizontal
                : math.min(size.width - margin.horizontal, Layout.cardWidth);
            cardHeight = size.height - margin.vertical;
            pad = cardHeight < 600 || landscape ? compactPadding : padding;
          }

          final metrics = CardMetrics(
            width: math.max(0, cardWidth - 2 * pad),
            height: math.max(0, cardHeight - 2 * pad),
            landscape: landscape,
            tablet: tablet,
          );

          return Padding(
            padding: margin,
            child: Align(
              alignment: tablet ? Alignment.center : Alignment.topCenter,
              child: SizedBox(
                width: cardWidth,
                height: cardHeight,
                child: GlassCard(
                  padding: pad,
                  halo: tablet,
                  child: Builder(builder: (context) => builder(context, metrics)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Lays [rows] of keys out in a grid of [columns], [gap] apart, filling the
/// given height. Each key says how many columns it spans.
class KeyGrid extends StatelessWidget {
  const KeyGrid({super.key, required this.rows, required this.columns, required this.gap});

  final List<List<GridKey>> rows;
  final int columns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) SizedBox(height: gap),
          Expanded(
            child: KeyRow(keys: rows[r], columns: columns, gap: gap),
          ),
        ],
      ],
    );
  }
}

class GridKey {
  const GridKey(this.child, {this.span = 1});
  final Widget child;
  final int span;
}

/// A key that spans [span] columns is as wide as [span] keys plus the gaps
/// between them; this widget lays a row out that way.
class KeyRow extends StatelessWidget {
  const KeyRow({super.key, required this.keys, required this.columns, required this.gap});

  final List<GridKey> keys;
  final int columns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final keyWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
        var x = 0.0;
        final children = <Widget>[];
        for (final key in keys) {
          final w = keyWidth * key.span + gap * (key.span - 1);
          children.add(Positioned(left: x, top: 0, bottom: 0, width: w, child: key.child));
          x += w + gap;
        }
        return Stack(children: children);
      },
    );
  }
}

/// Splits [available] between a block of [rows] key rows (each between
/// [rowMin] and [rowMax], [gap] apart) and the screen above it.
double keyBlockHeight({
  required double available,
  required int rows,
  required double rowMin,
  required double rowMax,
  required double gap,
}) {
  final min = rows * rowMin + (rows - 1) * gap;
  final max = rows * rowMax + (rows - 1) * gap;
  return available.clamp(min, max);
}

/// Hardware keyboard support for a keypad screen (tablets, Chromebooks and
/// phones with a keyboard). Keys reach [onKey] only while this screen is the
/// one showing and no sheet, menu or History drawer is open over it.
class KeyboardShortcuts extends StatefulWidget {
  const KeyboardShortcuts({super.key, required this.onKey, required this.child});

  /// Returns true when it used the key.
  final bool Function(KeyEvent event) onKey;
  final Widget child;

  @override
  State<KeyboardShortcuts> createState() => _KeyboardShortcutsState();
}

class _KeyboardShortcutsState extends State<KeyboardShortcuts> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handle);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handle);
    super.dispose();
  }

  bool _handle(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (!mounted || !TickerMode.valuesOf(context).enabled) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    final shell = Scaffold.maybeOf(context);
    if (shell != null && (shell.isDrawerOpen || shell.isEndDrawerOpen)) return false;
    final focused = FocusManager.instance.primaryFocus?.context?.widget;
    if (focused is EditableText) return false;
    return widget.onKey(event);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A screen whose content may not fit a very short window: it scrolls
/// instead of spilling out of the card.
class FitOrScroll extends StatelessWidget {
  const FitOrScroll({super.key, required this.available, required this.needed, required this.child});

  final double available;
  final double needed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (needed <= available + 0.5) return SizedBox(height: available, child: child);
    return SingleChildScrollView(
      child: SizedBox(height: needed, child: child),
    );
  }
}

/// A converter's card: the screen on top (it takes the free space), then
/// the form, an optional status line and the Details button. On a phone on
/// its side, the screen, status and button go on the left and the form on
/// the right. When the keyboard leaves too little room, the card scrolls.
class FormLayout extends StatelessWidget {
  const FormLayout({
    super.key,
    required this.metrics,
    required this.display,
    required this.form,
    required this.actions,
    this.status,
    this.displayMin = 88,
  });

  final CardMetrics metrics;
  final Widget Function(double width) display;
  final Widget form;
  final Widget actions;
  final Widget? status;
  final double displayMin;

  static const gap = Space.md;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final Widget content;
    if (m.landscape) {
      final leftWidth = (m.width - Space.md) * 0.45;
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: leftWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: displayMin),
                    child: display(leftWidth),
                  ),
                ),
                if (status != null) ...[const SizedBox(height: Space.sm), status!],
                const SizedBox(height: Space.sm),
                actions,
              ],
            ),
          ),
          const SizedBox(width: Space.md),
          Expanded(child: form),
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: displayMin),
              child: display(m.width),
            ),
          ),
          const SizedBox(height: gap),
          form,
          if (status != null) ...[const SizedBox(height: gap), status!],
          const SizedBox(height: gap),
          actions,
        ],
      );
    }
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: m.height),
        child: IntrinsicHeight(child: content),
      ),
    );
  }
}

/// Label above, the control, then the hint or error line.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child, this.message, this.isError = false});

  final String label;
  final Widget child;
  final String? message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label),
        const SizedBox(height: 6),
        child,
        if (message != null) ...[const SizedBox(height: 6), FieldMessage(message!, isError: isError)],
      ],
    );
  }
}

/// The Details button under each form ("All units", "Rate details", "BMI details").
class DetailsButton extends StatelessWidget {
  const DetailsButton({super.key, required this.label, required this.icon, required this.onTap});

  final String label;
  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => NeoButton(
    label: label,
    icon: icon,
    iconColor: AppColors.glow,
    expand: true,
    height: Layout.controlHeight,
    onTap: onTap,
  );
}

/// The tag on the From and To units in an "All units" list.
String pairTag({required bool isFrom, required bool isTo}) => [if (isFrom) 'From', if (isTo) 'To'].join(' · ');

/// From | swap | To, with the labels on one row and the pickers on the next.
class PairRow extends StatelessWidget {
  const PairRow({super.key, required this.from, required this.to, required this.swap});

  final Widget from;
  final Widget to;
  final Widget swap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(child: FieldLabel('From')),
            SizedBox(width: Layout.targetMin + 2 * Space.sm),
            Expanded(child: FieldLabel('To')),
          ],
        ),
        const SizedBox(height: 6),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: from),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                child: Center(child: swap),
              ),
              Expanded(child: to),
            ],
          ),
        ),
      ],
    );
  }
}
