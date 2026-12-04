// BMI calculator: the BMI, its WHO category and where it falls on the scale,
// from a height and weight in metric or US units.

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/bmi.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/display.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/sheets.dart';
import 'page_frame.dart';

Color categoryColor(BmiCategory c) => switch (c) {
  BmiCategory.under => AppColors.dataUnder,
  BmiCategory.healthy => AppColors.dataHealthy,
  BmiCategory.over => AppColors.dataOver,
  BmiCategory.obese => AppColors.dataObese,
};

class BmiPage extends StatefulWidget {
  const BmiPage({super.key});

  @override
  State<BmiPage> createState() => _BmiPageState();
}

class _BmiPageState extends State<BmiPage> {
  final _model = BmiModel();
  final _controllers = {for (final b in BmiBox.values) b: TextEditingController()};
  final _focus = {for (final b in BmiBox.values) b: FocusNode()};

  @override
  void initState() {
    super.initState();
    for (final node in _focus.values) {
      node.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Moving between height and weight is still typing: log only when focus
  /// leaves all of the boxes.
  void _onFocusChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_focus.values.any((f) => f.hasFocus)) return;
      _log();
    });
  }

  void _log() => AppScope.of(context).history.addUnique(CalcId.bmi, _model.historyEntry());

  void _switch(UnitSystem next) {
    setState(() {
      _model.switchSystem(next);
      for (final b in BmiBox.values) {
        _controllers[b]!.text = _model.boxes[b]!;
      }
    });
  }

  void _openDetails(BmiView view) {
    showDetailsSheet(
      context,
      title: 'BMI details',
      builder: (context) => DetailsBody(
        children: [
          const SheetNote('Work out your body mass index (BMI) from your height and weight.'),
          InfoList(
            rows: [
              InfoRow(label: 'Formula', value: view.formula),
              for (final c in BmiCategory.values)
                InfoRow(
                  label: c.label,
                  value: c.range,
                  dot: categoryColor(c),
                  highlighted: view.category == c,
                  tag: view.category == c ? 'Your BMI' : '',
                ),
              InfoRow(label: 'Healthy weight for your height', value: view.range, nowrapValue: true),
            ],
          ),
          const SheetNote(
            "Uses the WHO categories for adults aged 20 and older. BMI is a quick screening number: it doesn't "
            "measure body fat and isn't meant for children, teens or pregnancy. Talk to a doctor about your health.",
          ),
        ],
      ),
    );
  }

  Widget _box(
    BmiBox box, {
    required String suffix,
    required String placeholder,
    required String label,
    required BmiView view,
  }) {
    final height = box != BmiBox.weight;
    final error = height ? view.height.error != null && view.height.bad.contains(box) : view.weight.error != null;
    return NeoTextField(
      controller: _controllers[box]!,
      focusNode: _focus[box],
      suffix: suffix,
      placeholder: placeholder,
      semanticLabel: label,
      isError: error,
      maxLength: 12,
      textInputAction: box == BmiBox.weight ? TextInputAction.done : TextInputAction.next,
      onChanged: (text) => setState(() => _model.setBox(box, text)),
      onSubmitted: (_) => _log(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = _model.view();
    final metric = _model.system == UnitSystem.metric;
    final heightMsg = view.height.error ?? view.height.hint ?? '';
    final weightMsg = view.weight.error ?? view.weight.hint ?? '';

    return CardFrame(
      builder: (context, m) => FormLayout(
        metrics: m,
        displayMin: 132,
        display: (width) => DisplayPanel(
          width: width,
          center: true,
          compact: true,
          operation: view.operation,
          result: view.result,
          pending: view.bmi == null,
          resultLabel: 'BMI',
          padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, Space.ms),
          below: Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 20),
                    child: Text(
                      view.categoryText,
                      textAlign: TextAlign.right,
                      style: view.category == null
                          ? const TextStyle(color: AppColors.textMuted, fontSize: TextSizes.sm, height: 1.4)
                          : TextStyle(
                              color: categoryColor(view.category!),
                              fontSize: TextSizes.md,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: Space.xs),
                _Scale(position: view.markerPosition),
              ],
            ),
          ),
        ),
        form: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              label: 'Units',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Units'),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ChoicePill(
                          symbol: 'Metric',
                          name: 'cm · kg',
                          inline: true,
                          height: Layout.targetMin,
                          selected: metric,
                          onTap: () => _switch(UnitSystem.metric),
                        ),
                      ),
                      const SizedBox(width: Space.sm),
                      Expanded(
                        child: ChoicePill(
                          symbol: 'US',
                          name: 'ft · in · lb',
                          inline: true,
                          height: Layout.targetMin,
                          selected: !metric,
                          onTap: () => _switch(UnitSystem.us),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.ms),
            LabeledField(
              label: 'Height',
              message: heightMsg,
              isError: view.height.error != null,
              child: metric
                  ? _box(BmiBox.cm, suffix: 'cm', placeholder: 'e.g. 170', label: 'Height in centimeters', view: view)
                  : Row(
                      children: [
                        Expanded(
                          child: _box(
                            BmiBox.ft,
                            suffix: 'ft',
                            placeholder: 'e.g. 5',
                            label: 'Height, feet',
                            view: view,
                          ),
                        ),
                        const SizedBox(width: Space.sm),
                        Expanded(
                          child: _box(
                            BmiBox.inch,
                            suffix: 'in',
                            placeholder: 'e.g. 7',
                            label: 'Height, inches',
                            view: view,
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: Space.ms),
            LabeledField(
              label: 'Weight',
              message: weightMsg,
              isError: view.weight.error != null,
              child: _box(
                BmiBox.weight,
                suffix: _model.info.weightUnit,
                placeholder: metric ? 'e.g. 65' : 'e.g. 143',
                label: 'Weight',
                view: view,
              ),
            ),
          ],
        ),
        actions: DetailsButton(label: 'BMI details', icon: LucidePaths.info, onTap: () => _openDetails(view)),
      ),
    );
  }
}

/// The scale bar: under 18.5 · 18.5–25 · 25–30 · 30 and over, on a 15–40 scale,
/// with a marker at your BMI. The category says the same in words.
class _Scale extends StatelessWidget {
  const _Scale({required this.position});

  /// 0–1 along the bar, or null for no marker.
  final double? position;

  static const _segments = [
    (BmiCategory.under, 3.5),
    (BmiCategory.healthy, 6.5),
    (BmiCategory.over, 5.0),
    (BmiCategory.obese, 10.0),
  ];

  static const _ticks = [(0.14, '18.5'), (0.40, '25'), (0.60, '30')];

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 18,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  top: 5,
                  bottom: 5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.full),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _segments.length; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            flex: (_segments[i].$2 * 10).round(),
                            child: ColoredBox(color: categoryColor(_segments[i].$1).withValues(alpha: 0.9)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (position != null)
                  Positioned.fill(
                    child: CustomSingleChildLayout(
                      delegate: _AtFraction(position!),
                      child: Container(
                        width: 8,
                        height: 18,
                        decoration: BoxDecoration(
                          color: AppColors.text,
                          borderRadius: BorderRadius.circular(Radii.full),
                          boxShadow: [
                            const BoxShadow(color: Color(0xFF0E1116), spreadRadius: 2),
                            BoxShadow(color: AppColors.glowA(0.7), blurRadius: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 20,
            child: Stack(
              children: [
                for (final (at, label) in _ticks)
                  Positioned.fill(
                    child: CustomSingleChildLayout(
                      delegate: _AtFraction(at),
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: TextSizes.xs,
                          height: 20 / 12,
                          fontFeatures: Fonts.tabular,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Centers its child at a fraction of the parent's width.
class _AtFraction extends SingleChildLayoutDelegate {
  const _AtFraction(this.fraction);
  final double fraction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(size.width * fraction - childSize.width / 2, (size.height - childSize.height) / 2);

  @override
  bool shouldRelayout(_AtFraction oldDelegate) => oldDelegate.fraction != fraction;
}
