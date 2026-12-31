import 'package:web/web.dart' as web;

/// On the web the sign-in is kept in this browser's localStorage. Sign out on shared computers.
class AppStorage {
  static const _prefix = 'pcs_';

  static Future<String?> read(String key) async {
    try {
      return web.window.localStorage.getItem('$_prefix$key');
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String key, String value) async {
    try {
      web.window.localStorage.setItem('$_prefix$key', value);
    } catch (_) {}
  }

  static Future<void> delete(String key) async {
    try {
      web.window.localStorage.removeItem('$_prefix$key');
    } catch (_) {}
  }
}
