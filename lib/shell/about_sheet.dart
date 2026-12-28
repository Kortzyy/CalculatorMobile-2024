// "About" in the menu: the logo, the installed version, who made the app and
// where its exchange rates come from.

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/update_checker.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/feedback.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/sheets.dart';

Future<void> showAboutSheet(BuildContext context) {
  final updates = AppScope.of(context).updates;
  return showDetailsSheet(
    context,
    title: 'About',
    builder: (context) => _AboutDetails(version: updates.installedVersion, build: updates.installedBuild),
  );
}

class _AboutDetails extends StatefulWidget {
  const _AboutDetails({required this.version, required this.build});

  final String version;
  final String build;

  @override
  State<_AboutDetails> createState() => _AboutDetailsState();
}

class _AboutDetailsState extends State<_AboutDetails> {
  /// No browser could open the app's page: its address is shown instead.
  bool _unopened = false;

  Future<void> _openRepository() async {
    final opened = await openLink(repositoryPage);
    if (mounted) setState(() => _unopened = !opened);
  }

  @override
  Widget build(BuildContext context) {
    return DetailsBody(
      children: [
        const Padding(
          padding: EdgeInsets.only(top: Space.xs), // the logo's ring, when the sheet scrolls
          child: Row(
            children: [
              AppLogo(size: 64, radius: Radii.lg),
              SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Calculator',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: TextSizes.xl,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    SizedBox(height: Space.xs),
                    SheetNote('Eight calculators in one app'),
                  ],
                ),
              ),
            ],
          ),
        ),
        InfoList(
          rows: [
            InfoRow(label: 'Version', value: widget.version, highlighted: true),
            InfoRow(label: 'Build', value: widget.build),
            const InfoRow(label: 'Made by', value: 'Kortzyy'),
            const InfoRow(label: 'Exchange rates', value: 'Frankfurter', nowrapValue: true),
          ],
        ),
        if (_unopened) SheetNote("Couldn't open your browser. Go to $repositoryPage."),
        NeoButton(
          style: ButtonStyleKind.light,
          expand: true,
          height: Layout.controlHeight,
          label: 'View on GitHub',
          icon: LucidePaths.externalLink,
          onTap: _openRepository,
        ),
      ],
    );
  }
}
