// Every file under lib/src/ stays small enough to read in one go.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no Dart file in lib/src reaches the 18,000-byte ceiling', () {
    final dir = Directory('lib/src');
    expect(dir.existsSync(), isTrue, reason: 'lib/src/ must exist');
    final oversized = <String>[];
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        final bytes = entity.lengthSync();
        if (bytes >= 18000) {
          oversized.add('${entity.path} = $bytes bytes');
        }
      }
    }
    expect(
      oversized,
      isEmpty,
      reason:
          'split these files:\n'
          '${oversized.join('\n')}',
    );
  });
}
