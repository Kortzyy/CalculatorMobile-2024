// Speed and Time converters: a value, a From unit and a To unit. The value
// in every unit is in the "All units" sheet.

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/unit_converter.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/display.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/sheets.dart';
import 'page_frame.dart';

class UnitConverterPage extends StatefulWidget {
  const UnitConverterPage({super.key, required this.calc, required this.units, required this.label});

  final CalcId calc;
  final UnitSet units;

  /// The value box's label ("Speed", "Duration").
  final String label;

  @override
  State<UnitConverterPage> createState() => _UnitConverterPageState();
}

class _UnitConverterPageState extends State<UnitConverterPage> {
  late final _input = TextEditingController(text: widget.units.initialValue);
  final _focus = FocusNode();
  late String _from = widget.units.from;
  late String _to = widget.units.to;

  UnitSet get _set => widget.units;
  Unit get _fromUnit => _set.unit(_from);
  Unit get _toUnit => _set.unit(_to);

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _log();
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _log() =>
      AppScope.of(context).history
          .addUnique(widget.calc, UnitConverter.historyEntry(_input.text, _set, _fromUnit, _toUnit));

  Future<void> _pick({required bool from}) async {
    final current = from ? _from : _to;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0x00000000),
      barrierColor: AppColors.scrim,
      elevation: 0,
      builder: (context) => SheetFrame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHead(title: from ? 'From unit' : 'To unit', closeLabel: 'Close the ${from ? 'From' : 'To'} unit list'),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.sm, Space.md),
                children: [
                  for (final u in _set.units)
                    PickRow(
                      code: u.symbol,
                      name: u.name,
                      selected: u.id == current,
                      onTap: () => Navigator.of(context).pop(u.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => from ? _from = picked : _to = picked);
  }

  void _openDetails() {
    final value = UnitConverter.read(_input.text, _set).value;
    String tag(String id) => id == _from && id == _to
        ? 'From · To'
        : id == _from
        ? 'From'
        : id == _to
        ? 'To'
        : '';
    showDetailsSheet(
      context,
      title: 'All units',
      builder: (context) => DetailsBody(
        children: [
          SheetNote(_set.intro),
          InfoList(
            dense: _set.units.length > 7,
            rows: [
              InfoRow(label: 'Formula', value: UnitConverter.formula(_fromUnit, _toUnit)),
              for (final u in _set.units)
                InfoRow(
                  label: u.name,
                  tag: tag(u.id),
                  highlighted: u.id == _to,
                  nowrapValue: true,
                  value: value == null ? '—' : UnitConverter.resultText(value, _fromUnit, u),
                ),
            ],
          ),
          SheetNote(_set.note),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final read = UnitConverter.read(_input.text, _set);
    final value = read.value;

    return CardFrame(
      builder: (context, m) => FormLayout(
        metrics: m,
        display: (width) => DisplayPanel(
          width: width,
          center: true,
          operation: value == null ? '' : '${UnitConverter.inputText(value, _fromUnit)} =',
          result: value == null ? '—' : UnitConverter.resultText(value, _fromUnit, _toUnit),
          pending: value == null,
        ),
        form: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              label: widget.label,
              message: read.message,
              isError: read.isError,
              child: NeoTextField(
                controller: _input,
                focusNode: _focus,
                suffix: _fromUnit.symbol,
                isError: read.isError,
                semanticLabel: widget.label,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _log(),
              ),
            ),
            const SizedBox(height: Space.ms),
            PairRow(
              from: PickerBox(
                symbol: _fromUnit.symbol,
                name: _fromUnit.name,
                semanticLabel: 'From unit: ${_fromUnit.symbol}, ${_fromUnit.name}',
                onTap: () => _pick(from: true),
              ),
              to: PickerBox(
                symbol: _toUnit.symbol,
                name: _toUnit.name,
                semanticLabel: 'To unit: ${_toUnit.symbol}, ${_toUnit.name}',
                onTap: () => _pick(from: false),
              ),
              swap: SwapButton(
                vertical: false,
                semanticLabel: 'Swap From and To units',
                onTap: () => setState(() {
                  final from = _from;
                  _from = _to;
                  _to = from;
                }),
              ),
            ),
          ],
        ),
        actions: DetailsButton(label: 'All units', icon: LucidePaths.list, onTap: _openDetails),
      ),
    );
  }
}
