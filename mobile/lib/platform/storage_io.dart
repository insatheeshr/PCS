import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppStorage {
  static const _s = FlutterSecureStorage();

  static Future<String?> read(String key) => _s.read(key: key);
  static Future<void> write(String key, String value) => _s.write(key: key, value: value);
  static Future<void> delete(String key) => _s.delete(key: key);
}
