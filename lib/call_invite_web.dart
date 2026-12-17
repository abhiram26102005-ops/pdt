import 'package:web/web.dart' as web;

Future<bool> sendCallInvite(Uri room, Future<bool> Function() send) async {
  // Reserve a tab during the click, before the network request consumes the
  // browser user gesture. Only enter the room after the invite is delivered.
  final tab = web.window.open('about:blank', '_blank');
  try {
    if (tab != null) {
      tab.opener = null;
      tab.document.title = 'Starting call';
      tab.document.body?.textContent = 'Sending call invitation...';
    }
    if (!await send()) {
      tab?.close();
      return false;
    }
    if (tab == null || tab.closed) return true;
    tab.location.replace(room.toString());
    return false;
  } catch (_) {
    tab?.close();
    rethrow;
  }
}
