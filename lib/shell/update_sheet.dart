// "Check for updates" in the menu: the installed and the newest version, and
// a button to download the newest one when the installed one is behind. About
// has the same button.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/update_checker.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/feedback.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/sheets.dart';

/// Starts a check and shows its result.
Future<void> showUpdateSheet(BuildContext context) {
  final updates = AppScope.of(context).updates;
  unawaited(updates.check());
  return showDetailsSheet(
    context,
    title: 'App updates',
    builder: (context) => _UpdateDetails(updates: updates),
  );
}

class _UpdateDetails extends StatelessWidget {
  const _UpdateDetails({required this.updates});
  final UpdateChecker updates;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final latest = updates.latest;
        final published = latest?.published;
        return DetailsBody(
          children: [
            _StatusLine(updates: updates),
            InfoList(
              rows: [
                InfoRow(label: 'Installed version', value: updates.installedVersion),
                InfoRow(
                  label: 'Latest version',
                  value: latest?.version ?? '—',
                  highlighted: updates.status == UpdateStatus.available,
                ),
                if (published != null)
                  InfoRow(label: 'Released', value: DateFormat('MMM d, y', 'en_US').format(published.toLocal())),
              ],
            ),
            UpdateButton(updates: updates),
          ],
        );
      },
    );
  }
}

/// Downloads the newest version when the installed one is behind, and checks
/// again when it isn't. Its parent listens to [updates].
class UpdateButton extends StatefulWidget {
  const UpdateButton({super.key, required this.updates, this.upToDateLabel});

  final UpdateChecker updates;

  /// What it says when nothing newer is out, in place of "Check again".
  final String? upToDateLabel;

  @override
  State<UpdateButton> createState() => _UpdateButtonState();
}

class _UpdateButtonState extends State<UpdateButton> {
  /// The download, when no browser could open it: its address is shown instead.
  Uri? _unopened;

  Future<void> _open(Uri link) async {
    final opened = await openLink(link);
    if (mounted) setState(() => _unopened = opened ? null : link);
  }

  @override
  Widget build(BuildContext context) {
    final updates = widget.updates;
    final update = updates.status == UpdateStatus.available ? updates.latest : null;
    if (update != null) {
      // Only Android can install an APK. Without one, the release's page has the download
      final apk = defaultTargetPlatform == TargetPlatform.android ? update.apk : null;
      return DetailsBody(
        children: [
          SheetNote(
            _unopened != null
                ? "Couldn't open your browser. Go to $_unopened to download it."
                : apk != null
                ? 'Your browser downloads it from GitHub. Open the downloaded file to install the update.'
                : 'Opens the release page on GitHub, where you can download it.',
          ),
          NeoButton(
            style: ButtonStyleKind.accent,
            expand: true,
            height: Layout.controlHeight,
            label: 'Download version ${update.version}',
            icon: LucidePaths.download,
            onTap: () => _open(apk ?? update.page),
          ),
        ],
      );
    }
    final checking = updates.status == UpdateStatus.checking;
    final upToDate = switch (updates.status) {
      // While nothing is released, nothing is newer
      UpdateStatus.upToDate || UpdateStatus.noReleases => widget.upToDateLabel,
      _ => null,
    };
    return NeoButton(
      style: ButtonStyleKind.light,
      expand: true,
      height: Layout.controlHeight,
      label: checking ? 'Checking…' : upToDate ?? 'Check again',
      semanticLabel: upToDate == null ? null : '$upToDate. Check again',
      icon: upToDate == null ? LucidePaths.refresh : LucidePaths.check,
      onTap: checking ? null : updates.check,
    );
  }
}

/// The result in one sentence, with an icon.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.updates});
  final UpdateChecker updates;

  @override
  Widget build(BuildContext context) {
    final (Widget icon, String text) = switch (updates.status) {
      UpdateStatus.idle || UpdateStatus.checking => (const LoadingRing(size: 20), 'Checking for updates…'),
      UpdateStatus.upToDate => (
        const LucideIcon(LucidePaths.check, color: AppColors.glow),
        'You have the latest version.',
      ),
      UpdateStatus.available => (
        const LucideIcon(LucidePaths.update, color: AppColors.glow),
        'A new version is available.',
      ),
      UpdateStatus.noReleases => (
        const LucideIcon(LucidePaths.info, color: AppColors.textMuted),
        'No releases have been published yet.',
      ),
      UpdateStatus.failed => (const LucideIcon(LucidePaths.alert, color: AppColors.danger), updates.error),
    };
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          icon,
          const SizedBox(width: Space.ms),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppColors.text, fontSize: TextSizes.md, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
