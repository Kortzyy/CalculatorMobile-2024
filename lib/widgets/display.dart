// The screen: a dark inset with the muted expression line above the big,
// light, right-aligned result. Long results step down a size, then wrap,
// and finally scale down so nothing is ever cut off.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/standard_engine.dart' show ResultSize, resultSizeFor;
import '../theme/tokens.dart';
import 'controls.dart';
import 'painters.dart';

class DisplayPanel extends StatelessWidget {
  const DisplayPanel({
    super.key,
    required this.width,
    required this.operation,
    required this.result,
    this.pending = false,
    this.loading = false,
    this.mono = false,
    this.center = false,
    this.below,
    this.padding = const EdgeInsets.fromLTRB(Space.md, Space.ms, Space.md, Space.sm),
    this.compact = false,
    this.framed = true,
    this.operationSize = TextSizes.md,
    this.resultLabel = 'Result',
  });

  /// The panel's width, from the screen's layout: the result's size steps
  /// are a share of it, like the web app's `cqi` units.
  final double width;
  final String operation;
  final String result;

  /// A placeholder ("—"): shown muted.
  final bool pending;

  /// A skeleton bar in place of the result (Currency, while the first rate loads).
  final bool loading;

  /// JetBrains Mono, smaller sizes (Programmer).
  final bool mono;

  /// Converters center the result vertically; keypads keep it at the bottom.
  final bool center;

  /// Extra content under the result (the BMI category and scale).
  final Widget? below;
  final EdgeInsets padding;

  /// Short screens: smaller size caps.
  final bool compact;

  /// Draws its own inset frame (the Programmer's screen is framed by its parent).
  final bool framed;
  final double operationSize;
  final String resultLabel;

  @override
  Widget build(BuildContext context) {
    final innerWidth = math.max(0.0, width - padding.horizontal);
    final content = Builder(
      builder: (context) {
        final width = innerWidth;
        final cqi = innerWidth / 100;
        final step = resultSizeFor(result);
        final double fontSize;
        final double letterSpacing;
        if (mono) {
          fontSize = switch (step) {
            ResultSize.xl => math.min(40, 11 * cqi),
            ResultSize.l => math.min(32, 9 * cqi),
            ResultSize.m => math.min(26, 7.5 * cqi),
            ResultSize.s => math.min(22, 6 * cqi),
          };
          letterSpacing = 0;
        } else {
          final cap = compact ? 44.0 : 60.0;
          fontSize = switch (step) {
            ResultSize.xl => math.min(cap, 15 * cqi),
            ResultSize.l => math.min(math.min(48, cap), 12 * cqi),
            ResultSize.m => math.min(36, 9 * cqi),
            ResultSize.s => math.min(28, 7 * cqi),
          };
          letterSpacing = switch (step) {
            ResultSize.xl || ResultSize.l => -0.025 * fontSize,
            ResultSize.m => -0.015 * fontSize,
            ResultSize.s => -0.01 * fontSize,
          };
        }

        final resultStyle = TextStyle(
          color: pending ? AppColors.textMuted : AppColors.text,
          fontSize: fontSize,
          fontWeight: mono ? FontWeight.w400 : FontWeight.w300,
          fontFamily: mono ? Fonts.mono : null,
          height: mono ? 1.15 : 1.12,
          letterSpacing: letterSpacing,
          fontFeatures: Fonts.tabular,
        );

        final resultWidget = loading
            ? Align(
                alignment: Alignment.centerRight,
                child: SkeletonBar(width: math.min(width * 0.7, 256), height: fontSize * 0.62),
              )
            : Semantics(
                liveRegion: true,
                label: '$resultLabel: $result',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomRight,
                  child: SizedBox(
                    width: width,
                    child: Text(result, textAlign: TextAlign.right, style: resultStyle),
                  ),
                ),
              );

        final opStyle = TextStyle(
          color: AppColors.textMuted,
          fontSize: operationSize,
          height: 1.5,
          fontFeatures: Fonts.tabular,
        );

        return Column(
          mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (operation.isNotEmpty || !center)
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: operationSize * 1.5),
                child: Text(
                  _tail(operation, width, operationSize),
                  textAlign: TextAlign.right,
                  maxLines: 2,
                  overflow: TextOverflow.clip,
                  style: opStyle,
                ),
              ),
            const SizedBox(height: 2),
            Flexible(child: resultWidget),
            ?below,
          ],
        );
      },
    );

    final padded = Padding(padding: padding, child: content);
    if (!framed) return padded;
    return CustomPaint(
      painter: const InsetPainter(radius: Radii.lg, fill: AppColors.insetStrong, glowCorner: true),
      child: padded,
    );
  }

  /// A long expression keeps its end in view: "…+ 12 × 3".
  static String _tail(String text, double width, double fontSize) {
    final perLine = (width / (fontSize * 0.56)).floor();
    final max = perLine * 2 - 1;
    if (max <= 1 || text.length <= max) return text;
    return '…${text.substring(text.length - max + 1)}';
  }
}
