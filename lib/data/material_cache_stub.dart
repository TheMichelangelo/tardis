import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:http/http.dart' as http;

class MaterialCache {
  static Uri remoteUri(String path) {
    // Lesson routes change Uri.base. Public materials stay beside index.html,
    // relative to the document's <base href>, just like Flutter's bundled assets.
    final baseHref = BrowserPlatformLocation().getBaseHref() ?? '/';
    return Uri.base.resolve(baseHref).resolve(path);
  }

  static Future<Uint8List> readBytes(String path) async {
    try {
      return (await rootBundle.load(path)).buffer.asUint8List();
    } catch (_) {
      final response = await http.get(remoteUri(path));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      return response.bodyBytes;
    }
  }

  static Future<String> readString(String path) async =>
      utf8.decode(await readBytes(path));

  static Future<void> download(String path) async => readBytes(path);
}
