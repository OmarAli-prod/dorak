import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';

/// Ways into the app from outside it. main() feeds these; HomeShell acts on
/// them and sets them back to null. Tests and the web demo never feed them.
///
/// A machine sticker payload (dorak:machine:DRK-05), from the phone's own
/// camera or a tapped line notification. Validated where it is opened.
final requestedMachine = ValueNotifier<String?>(null);

/// A tab to show, from an app shortcut.
final requestedTab = ValueNotifier<int?>(null);

/// Tab indexes the shortcuts open; match HomeShell's destinations.
const scanTab = 1;
const profileTab = 3;

/// Listens for sticker links and long-press shortcuts. Failures only cost
/// the shortcut or link; the app works without them.
Future<void> listenForEntries() async {
  try {
    final links = AppLinks();
    // getInitialLink covers a cold start from the camera; the stream covers
    // links arriving while Dorak is already running.
    final first = await links.getInitialLink();
    if (first != null) requestedMachine.value = first.toString();
    links.uriLinkStream.listen(
      (uri) => requestedMachine.value = uri.toString(),
      onError: (Object e) => debugPrint('Link failed: $e'),
    );
  } on Object catch (e) {
    debugPrint('Deep links unavailable: $e');
  }
  try {
    const shortcuts = QuickActions();
    await shortcuts.initialize(
      (type) => requestedTab.value = type == 'lines' ? profileTab : scanTab,
    );
    await shortcuts.setShortcutItems(const [
      ShortcutItem(
        type: 'scan',
        localizedTitle: 'Scan a machine',
        icon: 'ic_shortcut_scan',
      ),
      ShortcutItem(
        type: 'lines',
        localizedTitle: 'Your lines',
        icon: 'ic_shortcut_lines',
      ),
    ]);
  } on Object catch (e) {
    debugPrint('Shortcuts unavailable: $e');
  }
}
