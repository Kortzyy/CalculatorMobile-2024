// History: each entry shows the expression (muted) above the result.
// Tapping an entry copies its result and shows a brief "Copied" badge.

import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/standard_engine.dart' show HistoryEntry;
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/sheets.dart';

class HistoryPanel extends StatelessWidget {
  const HistoryPanel({super.key, required this.calc, required this.onClose, this.handle = true});

  final CalcId calc;
  final VoidCallback onClose;
  final bool handle;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).history;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final entries = store.of(calc);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHead(title: 'History', closeLabel: 'Close history', handle: handle, onClose: onClose),
            Expanded(
              child: entries.isEmpty
                  ? _Empty(text: calc.emptyText)
                  : Semantics(
                      label: calc.historyLabel,
                      container: true,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                        itemCount: entries.length,
                        itemBuilder: (context, i) => _Entry(key: ObjectKey(entries[i]), entry: entries[i]),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, Space.md),
              child: NeoButton(
                label: 'Clear History',
                icon: LucidePaths.trash,
                style: ButtonStyleKind.danger,
                expand: true,
                onTap: entries.isEmpty
                    ? null
                    : () {
                        store.clear(calc);
                        SemanticsService.sendAnnouncement(View.of(context), 'History cleared', TextDirection.ltr);
                      },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              margin: const EdgeInsets.only(bottom: Space.xs),
              decoration: BoxDecoration(
                color: AppColors.glassChip,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.glassEdge),
                boxShadow: [BoxShadow(color: AppColors.glowA(0.18), blurRadius: 22)],
              ),
              child: const Center(child: LucideIcon(LucidePaths.history, color: AppColors.glow)),
            ),
            const SizedBox(height: Space.sm),
            const Text(
              'No history yet',
              style: TextStyle(color: AppColors.text, fontSize: TextSizes.md, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: Space.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted, fontSize: TextSizes.sm, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Entry extends StatefulWidget {
  const _Entry({super.key, required this.entry});
  final HistoryEntry entry;

  @override
  State<_Entry> createState() => _EntryState();
}

class _EntryState extends State<_Entry> {
  bool _copied = false;
  bool _failed = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    var ok = true;
    try {
      await Clipboard.setData(ClipboardData(text: widget.entry.result));
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _copied = true;
      _failed = !ok;
    });
    SemanticsService.sendAnnouncement(
      View.of(context),
      ok ? 'Copied ${widget.entry.result}' : "Couldn't copy the result",
      TextDirection.ltr,
    );
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return Semantics(
      button: true,
      label: '${entry.expression}, result ${entry.result}',
      hint: 'Select to copy the result',
      excludeSemantics: true,
      child: Pressable(
        onTap: _copy,
        scale: 0.99,
        lift: 0,
        builder: (context, pressed) => AnimatedContainer(
          duration: Motion.state,
          constraints: const BoxConstraints(minHeight: Layout.targetMin),
          padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.ms),
          decoration: BoxDecoration(
            color: pressed ? AppColors.whiteA(0.14) : const Color(0x00000000),
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    entry.expression,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: TextSizes.sm,
                      height: 1.5,
                      fontFeatures: Fonts.tabular,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.result,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: TextSizes.lg,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                      fontFeatures: Fonts.tabular,
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                top: 0,
                child: AnimatedOpacity(
                  opacity: _copied ? 1 : 0,
                  duration: Motion.state,
                  child: AnimatedSlide(
                    offset: Offset(0, _copied ? 0 : 0.15),
                    duration: Motion.state,
                    curve: Ease.out,
                    child: Row(
                      children: [
                        LucideIcon(
                          _failed ? LucidePaths.alert : LucidePaths.check,
                          size: 14,
                          color: _failed ? AppColors.danger : AppColors.glow,
                        ),
                        const SizedBox(width: Space.xs),
                        Text(
                          _failed ? "Couldn't copy" : 'Copied',
                          style: TextStyle(
                            color: _failed ? AppColors.danger : AppColors.glow,
                            fontSize: TextSizes.xs,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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
