import 'dart:typed_data';

import 'downloader_stub.dart'
    if (dart.library.js_interop) 'downloader_web.dart';

Future<bool> downloadImage(Uint8List bytes, String fileName) {
  return download(bytes, fileName);
}
