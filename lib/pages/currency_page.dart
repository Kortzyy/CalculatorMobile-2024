// Currency converter with real reference rates from the Frankfurter API.
// The rate date, source and Refresh Rates are in the "Rate details" sheet.

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/currency.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/display.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/sheets.dart';
import 'page_frame.dart';

class CurrencyPage extends StatefulWidget {
  const CurrencyPage({super.key, this.model});

  /// For tests: a model with a fake connection.
  final CurrencyModel? model;

  @override
  State<CurrencyPage> createState() => _CurrencyPageState();
}

class _CurrencyPageState extends State<CurrencyPage> {
  CurrencyModel? _model;
  late final AppLifecycleListener _lifecycle;
  final _amount = TextEditingController(text: '1');
  final _focus = FocusNode();

  CurrencyModel get model => _model!;

  @override
  void initState() {
    super.initState();
    // Back in the app after a failure: try again on its own
    _lifecycle = AppLifecycleListener(onResume: () => _model?.retryIfFailed());
    _focus.addListener(() {
      if (!_focus.hasFocus) _log();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_model == null) {
      _model = widget.model ?? CurrencyModel(store: AppScope.of(context).store);
      _model!.addListener(_changed);
      _model!.start();
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _model?.removeListener(_changed);
    if (widget.model == null) _model?.dispose();
    _amount.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _log() => AppScope.of(context).history.addUnique(CalcId.currency, model.historyEntry(_amount.text));

  Future<void> _pick({required bool from}) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0x00000000),
      barrierColor: AppColors.scrim,
      elevation: 0,
      builder: (context) => _CurrencyList(
        model: model,
        title: from ? 'From currency' : 'To currency',
        closeLabel: 'Close the ${from ? 'From' : 'To'} currency list',
        selected: from ? model.fromCode : model.toCode,
      ),
    );
    if (picked == null) return;
    from ? model.setFrom(picked) : model.setTo(picked);
  }

  void _openDetails() {
    showDetailsSheet(
      context,
      title: 'Rate details',
      builder: (context) => ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          final skeleton = model.loading && model.rate == null;
          Widget? bar(double width) => skeleton ? SkeletonBar(width: width, height: 14) : null;
          return DetailsBody(
            children: [
              const SheetNote(
                'Convert money between world currencies using the latest available reference exchange rates.',
              ),
              InfoList(
                rows: [
                  InfoRow(label: 'Rate', value: model.rateText, valueWidget: bar(144)),
                  InfoRow(label: 'From', value: model.describe(model.fromCode)),
                  InfoRow(label: 'To', value: model.describe(model.toCode)),
                  InfoRow(label: 'Rate date', value: model.dateText, valueWidget: bar(120)),
                  InfoRow(label: 'Last updated', value: model.fetchedText, valueWidget: bar(120)),
                  const InfoRow(label: 'Source', value: 'Frankfurter (frankfurter.dev)'),
                ],
              ),
              const SheetNote(
                'Reference rates from central banks and other official sources. They update during the day and are '
                'not live trading prices.',
              ),
              NeoButton(
                style: ButtonStyleKind.light,
                expand: true,
                height: Layout.controlHeight,
                label: model.loading ? 'Refreshing…' : 'Refresh Rates',
                iconWidget: model.loading
                    ? const LoadingRing(size: 18)
                    : const LucideIcon(LucidePaths.refresh, color: AppColors.ink),
                onTap: model.loading ? null : model.refreshAll,
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final amount = readAmount(_amount.text);
    final rate = model.rate;
    final loading = model.loading;
    final invalid = amount.error != null && !amount.empty;
    final listReady = model.listState == ListState.ready;

    final String operation;
    final String result;
    final bool pending;
    if (amount.value == null) {
      operation = '';
      result = '—';
      pending = true;
    } else {
      operation = '${formatAmount(amount.value!)} ${model.fromCode} =';
      if (rate != null) {
        result = model.convertedText(amount.value!);
        pending = loading;
      } else {
        result = loading ? '…' : '—';
        pending = true;
      }
    }

    String nameOf(String code) => model.names[code] ?? (model.listState == ListState.loading ? 'Loading…' : '');

    return CardFrame(
      builder: (context, m) => FormLayout(
        metrics: m,
        display: (width) => DisplayPanel(
          width: width,
          center: true,
          operation: operation,
          result: result,
          pending: pending,
          loading: loading && rate == null && amount.value != null,
        ),
        form: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              label: 'Amount',
              message: amount.error ?? '',
              isError: invalid,
              child: NeoTextField(
                controller: _amount,
                focusNode: _focus,
                suffix: model.fromCode,
                isError: invalid,
                semanticLabel: 'Amount',
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _log(),
              ),
            ),
            const SizedBox(height: Space.ms),
            PairRow(
              from: PickerBox(
                symbol: model.fromCode,
                name: nameOf(model.fromCode),
                semanticLabel: 'From currency: ${model.describe(model.fromCode)}',
                onTap: listReady ? () => _pick(from: true) : null,
              ),
              to: PickerBox(
                symbol: model.toCode,
                name: nameOf(model.toCode),
                semanticLabel: 'To currency: ${model.describe(model.toCode)}',
                onTap: listReady ? () => _pick(from: false) : null,
              ),
              swap: SwapButton(vertical: false, semanticLabel: 'Swap From and To currencies', onTap: model.swap),
            ),
          ],
        ),
        status: _Status(status: model.status(), onRetry: model.refreshAll),
        actions: DetailsButton(label: 'Rate details', icon: LucidePaths.info, onTap: _openDetails),
      ),
    );
  }
}

/// Loading, error or saved-rate notice, with Retry.
class _Status extends StatelessWidget {
  const _Status({required this.status, required this.onRetry});

  final CurrencyStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (status.kind == StatusKind.none) return const SizedBox.shrink();
    final text = Text(
      status.text,
      style: TextStyle(
        color: status.kind == StatusKind.loading ? AppColors.textMuted : AppColors.text,
        fontSize: TextSizes.sm,
        height: 1.4,
      ),
    );
    if (status.kind == StatusKind.loading) {
      return Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.xs),
          child: Row(
            children: [
              const LoadingRing(),
              const SizedBox(width: Space.ms),
              Expanded(child: text),
            ],
          ),
        ),
      );
    }
    final error = status.kind == StatusKind.error;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.sm, Space.sm),
        decoration: BoxDecoration(
          color: error ? const Color(0x8C461416) : const Color(0x8C42300C),
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(color: error ? const Color(0xB3FFADA6) : const Color(0xB3FFD27A)),
        ),
        child: Row(
          children: [
            LucideIcon(LucidePaths.alert, color: error ? AppColors.danger : AppColors.warning),
            const SizedBox(width: Space.ms),
            Expanded(child: text),
            if (status.canRetry) ...[
              const SizedBox(width: Space.sm),
              NeoButton(
                style: ButtonStyleKind.light,
                label: 'Retry',
                icon: LucidePaths.refresh,
                padding: Space.md,
                onTap: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The searchable currency list: Popular first, then every currency A–Z.
class _CurrencyList extends StatefulWidget {
  const _CurrencyList({required this.model, required this.title, required this.closeLabel, required this.selected});

  final CurrencyModel model;
  final String title;
  final String closeLabel;
  final String selected;

  @override
  State<_CurrencyList> createState() => _CurrencyListState();
}

class _CurrencyListState extends State<_CurrencyList> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final q = _search.text.trim();
    final rows = <Widget>[];
    void add(Currency c) => rows.add(
      PickRow(
        code: c.code,
        name: c.name,
        selected: c.code == widget.selected,
        onTap: () => Navigator.of(context).pop(c.code),
      ),
    );
    if (q.isNotEmpty) {
      model.search(q).forEach(add);
      if (rows.isEmpty) {
        rows.add(
          Padding(
            padding: const EdgeInsets.all(Space.ms),
            child: Text(
              'No currency matches “$q”',
              style: const TextStyle(color: AppColors.textMuted, fontSize: TextSizes.sm),
            ),
          ),
        );
      }
    } else {
      final popular = model.popular;
      if (popular.isNotEmpty) {
        rows.add(const PickGroupLabel('Popular'));
        popular.forEach(add);
      }
      rows.add(const PickGroupLabel('All currencies'));
      model.currencies.forEach(add);
    }

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: SheetFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHead(title: widget.title, closeLabel: widget.closeLabel),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.ms, 0, Space.ms, Space.sm),
              child: _SearchField(controller: _search, onChanged: (_) => setState(() {})),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.sm, Space.md), children: rows),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      textField: true,
      label: 'Search code or name',
      child: Container(
        height: Layout.targetMin,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: AppColors.inset,
          borderRadius: BorderRadius.circular(Radii.full),
          border: Border.all(color: AppColors.borderControl),
        ),
        alignment: Alignment.centerLeft,
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.search,
          cursorColor: AppColors.glow,
          style: const TextStyle(color: AppColors.text, fontSize: TextSizes.md),
          decoration: const InputDecoration.collapsed(
            hintText: 'Search code or name',
            hintStyle: TextStyle(color: AppColors.textPlaceholder, fontSize: TextSizes.md),
          ),
        ),
      ),
    );
  }
}
