// Temperature converter: type a temperature, tap its unit (°C, °F or K) and
// the unit to convert to. Everything else is in the "All units" sheet.

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/temperature.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/display.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/sheets.dart';
import 'page_frame.dart';

class TemperaturePage extends StatefulWidget {
  const TemperaturePage({super.key});

  @override
  State<TemperaturePage> createState() => _TemperaturePageState();
}

class _TemperaturePageState extends State<TemperaturePage> {
  final _input = TextEditingController(text: '25');
  final _focus = FocusNode();
  TempUnit _from = TempUnit.c;
  TempUnit _to = TempUnit.f;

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

  /// Adds the conversion on screen to History (on Done, or when leaving the box).
  void _log() =>
      AppScope.of(context).history.addUnique(CalcId.temperature, Temperature.historyEntry(_input.text, _from, _to));

  void _openDetails() {
    final read = Temperature.read(_input.text, _from);
    final value = read.value;
    String tag(TempUnit u) => u == _from && u == _to
        ? 'From · To'
        : u == _from
        ? 'From'
        : u == _to
        ? 'To'
        : '';
    showDetailsSheet(
      context,
      title: 'All units',
      builder: (context) => DetailsBody(
        children: [
          const SheetNote('Convert temperatures between Celsius, Fahrenheit and Kelvin.'),
          InfoList(
            rows: [
              InfoRow(label: 'Formula', value: Temperature.formula(_from, _to)),
              for (final u in TempUnit.values)
                InfoRow(
                  label: u.label,
                  tag: tag(u),
                  highlighted: u == _to,
                  value: value == null ? '—' : Temperature.withUnit(Temperature.convert(value, _from, u), u),
                ),
            ],
          ),
          const SheetNote('Absolute zero, the lowest possible temperature, is −273.15 °C, −459.67 °F or 0 K.'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final read = Temperature.read(_input.text, _from);
    final value = read.value;

    return CardFrame(
      builder: (context, m) => FormLayout(
        metrics: m,
        display: (width) => DisplayPanel(
          width: width,
          center: true,
          operation: value == null ? '' : '${Temperature.withUnit(value, _from, 10)} =',
          result: value == null ? '—' : Temperature.withUnit(Temperature.convert(value, _from, _to), _to),
          pending: value == null,
        ),
        form: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              label: 'Temperature',
              message: read.message,
              isError: read.isError,
              child: NeoTextField(
                controller: _input,
                focusNode: _focus,
                suffix: _from.symbol,
                allowNegative: true,
                isError: read.isError,
                semanticLabel: 'Temperature',
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _log(),
              ),
            ),
            const SizedBox(height: Space.ms),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _UnitChoices(label: 'From', selected: _from, onChanged: (u) => setState(() => _from = u)),
                      const SizedBox(height: Space.ms),
                      _UnitChoices(label: 'To', selected: _to, onChanged: (u) => setState(() => _to = u)),
                    ],
                  ),
                ),
                const SizedBox(width: Space.ms),
                Padding(
                  padding: const EdgeInsets.only(top: Space.lg),
                  child: SwapButton(
                    vertical: true,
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
          ],
        ),
        actions: DetailsButton(label: 'All units', icon: LucidePaths.list, onTap: _openDetails),
      ),
    );
  }
}

class _UnitChoices extends StatelessWidget {
  const _UnitChoices({required this.label, required this.selected, required this.onChanged});

  final String label;
  final TempUnit selected;
  final ValueChanged<TempUnit> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(label),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final u in TempUnit.values) ...[
                if (u != TempUnit.values.first) const SizedBox(width: Space.sm),
                Expanded(
                  child: ChoicePill(
                    symbol: u.symbol,
                    name: u.label,
                    selected: u == selected,
                    onTap: () => onChanged(u),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
