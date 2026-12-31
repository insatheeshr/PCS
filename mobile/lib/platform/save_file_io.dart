import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Writes the file to the phone and opens the share sheet (Drive, WhatsApp, email, Files).
Future<void> saveOrShareFile(List<int> bytes, String filename, {String? text}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles([XFile(file.path)], text: text);
}
