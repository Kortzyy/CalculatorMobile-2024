// Copying to the clipboard and screen reader announcements.

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Copies [text]. Returns false when the system refuses.
Future<bool> copyText(String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  } on Object {
    return false;
  }
}

/// Has the screen reader say [message].
void announce(BuildContext context, String message) =>
    SemanticsService.sendAnnouncement(View.of(context), message, TextDirection.ltr);
