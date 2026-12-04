// Programmer calculator: one screen with the value in every base (tap a row
// to type in that base; each row has its own copy button), the bit width,
// then a 6 × 5 keypad:
//   AC ⌫ D E F ÷ / AND OR A B C × / XOR NOT 7 8 9 − / << >> 4 5 6 + / 0 1 2 3 =

import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/programmer_engine.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/display.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/painters.dart';
import 'page_frame.dart';

class ProgrammerPage extends StatefulWidget {
  const ProgrammerPage({super.key});

  @override
  State<ProgrammerPage> createState() => _ProgrammerPageState();
}

class _ProgrammerPageState extends State<ProgrammerPage> {
  final _engine = ProgrammerEngine();

  void _run(void Function() action) => setState(action);

  void _equals() => _run(() {
    final entry = _engine.calculate();
    if (entry != null) AppScope.of(context).history.add(CalcId.programmer, entry);
  });

  static const _keyOps = {'+': '+', '-': '-', '*': '*', '/': '/', '&': '&', '|': '|', '^': '^', '<': '<<', '>': '>>'};

  bool _onKey(KeyEvent event) {
    final ch = event.character;
    final key = event.logicalKey;
    if (ch != null && RegExp(r'^[0-9a-fA-F]$').hasMatch(ch)) {
      final digit = ch.toUpperCase();
      if (_engine.digitEnabled(digit)) _run(() => _engine.addDigit(digit));
      return true;
    }
    if (ch != null && _keyOps.containsKey(ch)) {
      _run(() => _engine.addOp(_keyOps[ch]!));
      return true;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter || ch == '=') {
      _equals();
      return true;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _run(_engine.backspace);
      return true;
    }
    if (key == LogicalKeyboardKey.escape) {
      _run(_engine.clear);
      return true;
    }
    if (ch == '~') {
      _run(_engine.not);
      return true;
    }
    return false;
  }

  Widget _digit(String d) => NeoKey(
    kind: KeyKind.digit,
    label: d,
    fontSize: TextSizes.lg,
    enabled: _engine.digitEnabled(d),
    onTap: () => _run(() => _engine.addDigit(d)),
  );

  Widget _op(String op, String glyph, String label) => NeoKey(
    kind: KeyKind.fn,
    label: glyph,
    semanticLabel: label,
    fontSize: 22,
    onTap: () => _run(() => _engine.addOp(op)),
  );

  Widget _bit(String op, String glyph, [String? label]) => NeoKey(
    kind: KeyKind.alt,
    label: glyph,
    semanticLabel: label,
    fontSize: TextSizes.sm,
    onTap: () => _run(() => _engine.addOp(op)),
  );

  List<List<GridKey>> get _rows => [
    [
      GridKey(
        NeoKey(
          kind: KeyKind.danger,
          label: 'AC',
          semanticLabel: 'All clear',
          fontSize: TextSizes.md,
          onTap: () => _run(_engine.clear),
        ),
      ),
      GridKey(
        NeoKey(
          kind: KeyKind.fn,
          icon: LucidePaths.delete,
          semanticLabel: 'Delete',
          onTap: () => _run(_engine.backspace),
        ),
      ),
      GridKey(_digit('D')),
      GridKey(_digit('E')),
      GridKey(_digit('F')),
      GridKey(_op('/', '÷', 'Divide')),
    ],
    [
      GridKey(_bit('&', 'AND')),
      GridKey(_bit('|', 'OR')),
      GridKey(_digit('A')),
      GridKey(_digit('B')),
      GridKey(_digit('C')),
      GridKey(_op('*', '×', 'Multiply')),
    ],
    [
      GridKey(_bit('^', 'XOR')),
      GridKey(NeoKey(kind: KeyKind.alt, label: 'NOT', fontSize: TextSizes.sm, onTap: () => _run(_engine.not))),
      GridKey(_digit('7')),
      GridKey(_digit('8')),
      GridKey(_digit('9')),
      GridKey(_op('-', '−', 'Subtract')),
    ],
    [
      GridKey(_bit('<<', '<<', 'Shift left')),
      GridKey(_bit('>>', '>>', 'Shift right')),
      GridKey(_digit('4')),
      GridKey(_digit('5')),
      GridKey(_digit('6')),
      GridKey(_op('+', '+', 'Add')),
    ],
    [
      GridKey(_digit('0'), span: 2),
      GridKey(_digit('1')),
      GridKey(_digit('2')),
      GridKey(_digit('3')),
      GridKey(NeoKey(kind: KeyKind.eq, label: '=', semanticLabel: 'Equals', onTap: _equals)),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    return KeyboardShortcuts(
      onKey: _onKey,
      child: CardFrame(padding: 10, compactPadding: 8, builder: (context, m) => _layout(m)),
    );
  }

  Widget _layout(CardMetrics m) {
    const stackGap = Space.sm;
    const keyGap = 6.0;
    const keyMax = 60.0;
    const displayMin = 64.0;

    double screen(double rowH) => 4 + displayMin + 4 * rowH; // display + 4 readouts + frame
    double widthBar(double rowH) => rowH + 6;
    double keys(double rowH) => 5 * rowH + 4 * keyGap;

    if (m.landscape) {
      final rightWidth = m.width * 0.55;
      final leftWidth = m.width - rightWidth - Space.md;
      const rowMin = Layout.rowMinShort;
      final leftNeeded = screen(rowMin) + 6 + widthBar(rowMin);
      return FitOrScroll(
        available: m.height,
        needed: [leftNeeded, keys(rowMin)].reduce((a, b) => a > b ? a : b),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: leftWidth, child: _modeBar(leftWidth, rowMin)),
            const SizedBox(width: Space.md),
            Expanded(
              child: KeyGrid(rows: _rows, columns: 6, gap: keyGap),
            ),
          ],
        ),
      );
    }

    final at44 = screen(Layout.targetMin) + 6 + widthBar(Layout.targetMin) + stackGap + keys(Layout.targetMin);
    final rowMin = m.height >= at44 ? Layout.targetMin : Layout.rowMinShort;
    final modeMin = screen(rowMin) + 6 + widthBar(rowMin);
    final keysH = keyBlockHeight(
      available: m.height - stackGap - modeMin,
      rows: 5,
      rowMin: rowMin,
      rowMax: keyMax,
      gap: keyGap,
    );
    return FitOrScroll(
      available: m.height,
      needed: modeMin + stackGap + keysH,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _modeBar(m.width, rowMin)),
          const SizedBox(height: stackGap),
          SizedBox(
            height: keysH,
            child: KeyGrid(rows: _rows, columns: 6, gap: keyGap),
          ),
        ],
      ),
    );
  }

  /// The screen (display + readouts) and the bit width.
  Widget _modeBar(double width, double rowH) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CustomPaint(
            painter: const InsetPainter(radius: Radii.lg, fill: AppColors.insetStrong, glowCorner: true),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: DisplayPanel(
                      width: width - 4,
                      operation: _engine.operationText,
                      result: _engine.resultText,
                      mono: true,
                      framed: false,
                      operationSize: TextSizes.sm,
                      padding: const EdgeInsets.fromLTRB(Space.ms, Space.sm, Space.ms, Space.xs),
                    ),
                  ),
                  for (final b in NumberBase.values)
                    _Readout(
                      base: b,
                      value: _engine.readout(b),
                      active: _engine.base == b,
                      height: rowH,
                      onSelect: () => _run(() => _engine.setBase(b)),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SegmentedControl<int>(
          options: ProgrammerEngine.bitWidths,
          selected: _engine.width,
          labelOf: (w) => '$w-bit',
          height: rowH,
          padding: 3,
          semanticsLabel: 'Bit width',
          onChanged: (w) => _run(() => _engine.setWidth(w)),
        ),
      ],
    );
  }
}

/// One base's row: tap it to type in that base; the copy button copies the value.
class _Readout extends StatefulWidget {
  const _Readout({
    required this.base,
    required this.value,
    required this.active,
    required this.height,
    required this.onSelect,
  });

  final NumberBase base;
  final String value;
  final bool active;
  final double height;
  final VoidCallback onSelect;

  @override
  State<_Readout> createState() => _ReadoutState();
}

class _ReadoutState extends State<_Readout> {
  bool? _copyOk;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final name = widget.base.label;
    var ok = true;
    try {
      await Clipboard.setData(ClipboardData(text: widget.value.replaceAll(' ', '')));
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _copyOk = ok);
    SemanticsService.sendAnnouncement(
      View.of(context),
      ok ? '$name value copied' : "Couldn't copy the $name value",
      TextDirection.ltr,
    );
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _copyOk = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final isBin = widget.base == NumberBase.bin;
    final copyIcon = _copyOk == null
        ? LucidePaths.copy
        : _copyOk!
        ? LucidePaths.check
        : LucidePaths.alert;
    final copyColor = _copyOk == null
        ? AppColors.textMuted
        : _copyOk!
        ? AppColors.glow
        : AppColors.danger;
    return SizedBox(
      height: widget.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Semantics(
              button: true,
              selected: active,
              label: '${widget.base.label}, ${widget.value}',
              excludeSemantics: true,
              child: Pressable(
                onTap: widget.onSelect,
                scale: 1,
                lift: 0,
                builder: (context, pressed) => AnimatedContainer(
                  duration: Motion.state,
                  padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.ms, 0),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.accentSubtle
                        : pressed
                        ? AppColors.whiteA(0.14)
                        : const Color(0x00000000),
                    borderRadius: BorderRadius.circular(Radii.md),
                    border: Border.all(color: active ? const Color(0x8C508CFF) : const Color(0x00000000)),
                  ),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: Motion.state,
                        width: 44,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? AppColors.accent : AppColors.whiteA(0.08),
                          borderRadius: BorderRadius.circular(Radii.full),
                          boxShadow: active
                              ? [
                                  BoxShadow(color: AppColors.glowA(0.6), spreadRadius: 2),
                                  BoxShadow(color: AppColors.accentA(0.7), blurRadius: 12),
                                ]
                              : const [],
                        ),
                        child: Text(
                          widget.base.label,
                          style: TextStyle(
                            color: active ? AppColors.onAccent : AppColors.textMuted,
                            fontSize: TextSizes.xs,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.72,
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.sm),
                      Expanded(
                        // Long values (64-bit BIN) wrap at the 4-digit groups, then scale down to fit the row
                        child: LayoutBuilder(
                          builder: (context, c) => FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: SizedBox(
                              width: c.maxWidth,
                              child: Text(
                                widget.value,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: active ? AppColors.text : AppColors.textMuted,
                                  fontFamily: Fonts.mono,
                                  fontSize: isBin ? TextSizes.xs : TextSizes.sm,
                                  height: 1.3,
                                  fontFeatures: Fonts.tabular,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 2),
          Semantics(
            button: true,
            label: 'Copy ${widget.base.label} value',
            excludeSemantics: true,
            child: Pressable(
              onTap: _copy,
              builder: (context, pressed) => Container(
                width: widget.height,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: pressed ? AppColors.whiteA(0.14) : const Color(0x00000000),
                  borderRadius: BorderRadius.circular(Radii.full),
                ),
                child: LucideIcon(copyIcon, size: 16, color: copyColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
