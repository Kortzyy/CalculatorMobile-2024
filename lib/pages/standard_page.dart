// Standard and Scientific calculators. Scientific adds a dark function tray
// (DEG | RAD and trigonometry · powers and roots · logarithms and constants)
// above the same number block as Standard.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/standard_engine.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/display.dart';
import '../widgets/lucide_icon.dart';
import 'page_frame.dart';

class StandardPage extends StatefulWidget {
  const StandardPage({super.key, required this.scientific});

  final bool scientific;

  @override
  State<StandardPage> createState() => _StandardPageState();
}

class _StandardPageState extends State<StandardPage> {
  final _engine = StandardEngine();

  CalcId get _calc => widget.scientific ? CalcId.scientific : CalcId.standard;

  void _run(void Function() action) => setState(action);

  void _equals() => _run(() {
    final entry = _engine.calculate();
    if (entry != null) AppScope.of(context).history.add(_calc, entry);
  });

  bool _onKey(KeyEvent event) {
    final ch = event.character;
    final key = event.logicalKey;
    if (ch != null && RegExp(r'^[0-9.]$').hasMatch(ch)) {
      _run(() => _engine.addNumber(ch));
      return true;
    }
    final ops = widget.scientific ? const ['+', '-', '*', '/'] : const ['+', '-', '*', '/', '%'];
    if (ch != null && ops.contains(ch)) {
      _run(() => _engine.addOperator(ch));
      return true;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter || ch == '=') {
      _equals();
      return true;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _run(_engine.deleteLast);
      return true;
    }
    if (key == LogicalKeyboardKey.escape) {
      _run(_engine.clearAll);
      return true;
    }
    return false;
  }

  // ── Keys ──

  Widget _digit(String d, {String? label}) =>
      NeoKey(kind: KeyKind.digit, label: d, semanticLabel: label, onTap: () => _run(() => _engine.addNumber(d)));

  Widget _op(String op, String glyph, String label) =>
      NeoKey(kind: KeyKind.fn, label: glyph, semanticLabel: label, onTap: () => _run(() => _engine.addOperator(op)));

  Widget _fn(SciFunction fn, String glyph, String label) =>
      NeoKey(kind: KeyKind.alt, label: glyph, semanticLabel: label, onTap: () => _run(() => _engine.applyFunction(fn)));

  List<List<GridKey>> get _numberRows => [
    [
      GridKey(NeoKey(kind: KeyKind.danger, label: 'C', semanticLabel: 'Clear', onTap: () => _run(_engine.clearAll))),
      GridKey(_op('%', '%', 'Percent')),
      GridKey(
        NeoKey(
          kind: KeyKind.fn,
          icon: LucidePaths.delete,
          semanticLabel: 'Delete',
          onTap: () => _run(_engine.deleteLast),
        ),
      ),
      GridKey(_op('/', '÷', 'Divide')),
    ],
    [GridKey(_digit('7')), GridKey(_digit('8')), GridKey(_digit('9')), GridKey(_op('*', '×', 'Multiply'))],
    [GridKey(_digit('4')), GridKey(_digit('5')), GridKey(_digit('6')), GridKey(_op('-', '−', 'Subtract'))],
    [GridKey(_digit('1')), GridKey(_digit('2')), GridKey(_digit('3')), GridKey(_op('+', '+', 'Add'))],
    [
      GridKey(_digit('0'), span: 2),
      GridKey(_digit('.', label: 'Decimal point')),
      GridKey(NeoKey(kind: KeyKind.eq, label: '=', semanticLabel: 'Equals', onTap: _equals)),
    ],
  ];

  List<List<GridKey>> get _fnRows => [
    [
      GridKey(_AngleToggle(isDeg: _engine.isDeg, onChanged: (deg) => _run(() => _engine.isDeg = deg)), span: 2),
      GridKey(_fn(SciFunction.sin, 'sin', 'Sine')),
      GridKey(_fn(SciFunction.cos, 'cos', 'Cosine')),
      GridKey(_fn(SciFunction.tan, 'tan', 'Tangent')),
    ],
    [
      GridKey(_fn(SciFunction.sq, 'x²', 'Square')),
      GridKey(NeoKey(kind: KeyKind.alt, label: 'xʸ', semanticLabel: 'Power', onTap: () => _run(_engine.addPower))),
      GridKey(
        NeoKey(
          kind: KeyKind.alt,
          icon: LucidePaths.radical,
          iconSize: 20,
          semanticLabel: 'Square root',
          onTap: () => _run(() => _engine.applyFunction(SciFunction.sqrt)),
        ),
      ),
      GridKey(_fn(SciFunction.inv, '1/x', 'Reciprocal')),
      GridKey(_fn(SciFunction.sign, '±', 'Change sign')),
    ],
    [
      GridKey(_fn(SciFunction.log, 'log', 'Logarithm, base 10')),
      GridKey(_fn(SciFunction.ln, 'ln', 'Natural logarithm')),
      GridKey(_fn(SciFunction.pi, 'π', 'Pi')),
      GridKey(_fn(SciFunction.e, 'e', "Euler's number")),
      GridKey(_fn(SciFunction.fact, 'n!', 'Factorial')),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    return KeyboardShortcuts(
      onKey: _onKey,
      child: CardFrame(builder: (context, m) => widget.scientific ? _scientific(m) : _standard(m)),
    );
  }

  DisplayPanel _display(double width, {bool compact = false}) =>
      DisplayPanel(width: width, operation: _engine.prettyExpression, result: _engine.result, compact: compact);

  Widget _standard(CardMetrics m) {
    const stackGap = Space.ms;
    const keyGap = 10.0;
    const keyMax = 72.0;
    const displayMin = 96.0;

    if (m.landscape) {
      // The screen beside the keys
      final keysWidth = m.width * 1.25 / 2.25;
      final rowMin = m.height < 5 * Layout.targetMin + 4 * 8 ? Layout.rowMinShort : Layout.targetMin;
      final needed = 5 * rowMin + 4 * 8;
      return FitOrScroll(
        available: m.height,
        needed: needed,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _display(m.width - keysWidth - Space.md, compact: true)),
            const SizedBox(width: Space.md),
            SizedBox(
              width: keysWidth,
              child: KeyGrid(rows: _numberRows, columns: 4, gap: 8),
            ),
          ],
        ),
      );
    }

    final fitsTall = m.height >= displayMin + stackGap + 5 * Layout.targetMin + 4 * keyGap;
    final rowMin = fitsTall ? Layout.targetMin : Layout.rowMinShort;
    final gap = fitsTall ? keyGap : Space.sm;
    final keys = keyBlockHeight(
      available: m.height - stackGap - displayMin,
      rows: 5,
      rowMin: rowMin,
      rowMax: keyMax,
      gap: gap,
    );
    final needed = displayMin + stackGap + keys;
    return FitOrScroll(
      available: m.height,
      needed: needed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _display(m.width, compact: !fitsTall)),
          const SizedBox(height: stackGap),
          SizedBox(
            height: keys,
            child: KeyGrid(rows: _numberRows, columns: 4, gap: gap),
          ),
        ],
      ),
    );
  }

  Widget _scientific(CardMetrics m) {
    const stackGap = Space.ms;
    const trayPad = Space.sm;
    const fnMax = 52.0;
    const keyMax = 64.0;
    const displayMin = 96.0;
    const gap = Space.sm;

    double tray(double rowH) => 3 * rowH + 2 * gap + 2 * trayPad;
    double numbers(double rowH) => 5 * rowH + 4 * gap;

    if (m.landscape) {
      // Screen over the function tray, the number block beside them
      final numbersWidth = m.width * 0.5;
      final leftWidth = m.width - numbersWidth - Space.md;
      final rowMin = m.height < 5 * Layout.targetMin + 4 * gap ? Layout.rowMinShort : Layout.targetMin;
      final trayH = tray(rowMin);
      final needed = numbers(rowMin);
      final leftNeeded = trayH + stackGap + 56;
      return FitOrScroll(
        available: m.height,
        needed: [needed, leftNeeded].reduce((a, b) => a > b ? a : b),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: leftWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _display(leftWidth, compact: true)),
                  const SizedBox(height: stackGap),
                  SizedBox(height: trayH, child: _tray(trayPad, gap)),
                ],
              ),
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: KeyGrid(rows: _numberRows, columns: 4, gap: gap),
            ),
          ],
        ),
      );
    }

    // Function rows and number rows grow at the same pace (3 : 5 rows)
    final minAt44 = displayMin + 2 * stackGap + tray(Layout.targetMin) + numbers(Layout.targetMin);
    final rowMin = m.height >= minAt44 ? Layout.targetMin : Layout.rowMinShort;
    final available = m.height - displayMin - 2 * stackGap;
    final minTotal = tray(rowMin) + numbers(rowMin);
    final maxTotal = tray(fnMax) + numbers(keyMax);
    final t = maxTotal == minTotal ? 1.0 : ((available - minTotal) / (maxTotal - minTotal)).clamp(0.0, 1.0);
    final fnRow = rowMin + t * (fnMax - rowMin);
    final numRow = rowMin + t * (keyMax - rowMin);
    final trayH = tray(fnRow);
    final numbersH = numbers(numRow);
    final needed = displayMin + 2 * stackGap + trayH + numbersH;

    return FitOrScroll(
      available: m.height,
      needed: needed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _display(m.width, compact: rowMin < Layout.targetMin)),
          const SizedBox(height: stackGap),
          SizedBox(height: trayH, child: _tray(trayPad, gap)),
          const SizedBox(height: stackGap),
          SizedBox(
            height: numbersH,
            child: KeyGrid(rows: _numberRows, columns: 4, gap: gap),
          ),
        ],
      ),
    );
  }

  Widget _tray(double pad, double gap) => InsetBox(
    radius: Radii.lg + 2,
    fill: AppColors.insetStrong,
    padding: EdgeInsets.all(pad),
    child: KeyGrid(rows: _fnRows, columns: 5, gap: gap),
  );
}

/// DEG | RAD: two joined gray keys; the angle unit in use is blue.
class _AngleToggle extends StatelessWidget {
  const _AngleToggle({required this.isDeg, required this.onChanged});

  final bool isDeg;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget half(String label, bool deg, BorderRadius Function(Radius round) shape) {
      final selected = isDeg == deg;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          child: Pressable(
            onTap: () => onChanged(deg),
            lift: 0,
            haptic: true,
            builder: (context, pressed) => LayoutBuilder(
              builder: (context, constraints) => AnimatedContainer(
                duration: Motion.state,
                curve: Ease.out,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: selected ? null : AppGradients.pillGray,
                  color: selected ? AppColors.accent : null,
                  borderRadius: shape(Radius.circular(constraints.maxHeight / 2)),
                  border: selected ? null : Border.all(color: AppColors.whiteA(0.14)),
                  boxShadow: selected
                      ? [
                          BoxShadow(color: AppColors.glowA(0.6), spreadRadius: 2),
                          BoxShadow(color: AppColors.glowA(0.35), blurRadius: 14),
                        ]
                      : const [],
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? AppColors.onAccent : AppColors.text,
                    fontSize: TextSizes.sm,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.28,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: 'Angle unit',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          half('DEG', true, (round) => BorderRadius.horizontal(left: round, right: const Radius.circular(8))),
          const SizedBox(width: Space.xs),
          half('RAD', false, (round) => BorderRadius.horizontal(left: const Radius.circular(8), right: round)),
        ],
      ),
    );
  }
}
