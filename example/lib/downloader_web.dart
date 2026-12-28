import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

Future<bool> download(Uint8List bytes, String fileName) async {
  try {
    final base64 = base64Encode(bytes);
    final anchor = web.HTMLAnchorElement()
      ..href = 'data:application/octet-stream;base64,$base64'
      ..setAttribute('download', fileName);

    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    return true;
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Error downloading image: $e');
    }
    return false;
  }
}
