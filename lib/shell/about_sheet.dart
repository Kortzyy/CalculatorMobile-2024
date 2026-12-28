// "About" in the menu: the logo, the installed version and whether it is the
// latest one, who made the app and where its exchange rates come from.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/update_checker.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/sheets.dart';
import 'update_sheet.dart' show UpdateButton;

/// Starts a check, so About can say whether this is the latest version.
Future<void> showAboutSheet(BuildContext context) {
  final updates = AppScope.of(context).updates;
  unawaited(updates.check());
  return showDetailsSheet(
    context,
    title: 'About',
    builder: (context) => ListenableBuilder(
      listenable: updates,
      builder: (context, _) => _AboutDetails(updates: updates),
    ),
  );
}

class _AboutDetails extends StatelessWidget {
  const _AboutDetails({required this.updates});
  final UpdateChecker updates;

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
                      appName,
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
            InfoRow(label: 'Version', value: updates.installedVersion, highlighted: true),
            InfoRow(label: 'Build', value: updates.installedBuild),
            const InfoRow(label: 'Made by', value: 'Kortzyy'),
            const InfoRow(label: 'Exchange rates', value: 'Frankfurter', nowrapValue: true),
          ],
        ),
        if (updates.status == UpdateStatus.failed) SheetNote("Couldn't check for updates. ${updates.error}"),
        UpdateButton(updates: updates, upToDateLabel: "You're in latest Version"),
      ],
    );
  }
}
