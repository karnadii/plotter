import 'dart:io';

import 'package:flutter/foundation.dart';

Future<bool> download(Uint8List bytes, String fileName) async {
  if (Platform.isLinux || Platform.isMacOS || Platform.isWindows) {
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home != null) {
      try {
        final file = File('$home/Downloads/$fileName');
        await file.writeAsBytes(bytes);
        if (kDebugMode) {
          debugPrint('Image saved to ${file.path}');
        }
        return true;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error saving image: $e');
        }
        return false;
      }
    }
    return false;
  } else {
    if (kDebugMode) {
      debugPrint(
        'Saving to disk is not supported on this platform without additional dependencies.',
      );
    }
    return false;
  }
}
