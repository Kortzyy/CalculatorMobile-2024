// Copying to the clipboard, opening links and screen reader announcements.

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// Copies [text]. Returns false when the system refuses.
Future<bool> copyText(String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  } on Object {
    return false;
  }
}

/// Opens [link] in the browser. Returns false when no app can open it.
Future<bool> openLink(Uri link) async {
  try {
    return await launchUrl(link, mode: LaunchMode.externalApplication);
  } on Object {
    return false;
  }
}

/// Has the screen reader say [message].
void announce(BuildContext context, String message) =>
    SemanticsService.sendAnnouncement(View.of(context), message, TextDirection.ltr);
