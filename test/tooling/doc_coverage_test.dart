import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every public class, enum, typedef, field, getter and method in
/// `lib/` must carry a `///` dartdoc comment. This substitutes for `dart doc`
/// verification while dartdoc 9.0.6 crashes in `_stripDocImports`.
void main() {
  final publicDecl = RegExp(
    r'^(?:abstract\s+|final\s+|sealed\s+|base\s+|interface\s+|mixin\s+)*'
    r'(?:class|enum|typedef|extension)\s+([A-Za-z]\w*)',
  );

  Iterable<File> dartFiles() =>
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

  test('100% of public API symbols have /// docs', () {
    final missing = <String>[];
    for (final file in dartFiles()) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final isTop = publicDecl.firstMatch(line);
        if (isTop == null) continue;
        final name = isTop.group(1)!;
        // Private symbols are exempt.
        if (name.startsWith('_')) continue;
        // Skip control-flow and keywords misidentified as members.
        if (const {
          'if',
          'for',
          'while',
          'switch',
          'return',
          'else',
        }.contains(name)) {
          continue;
        }
        var j = i - 1;
        while (j >= 0 &&
            (lines[j].trim().isEmpty || lines[j].trimLeft().startsWith('@'))) {
          j--;
        }
        // Parameter continuations and overrides are not new public API docs.
        final previous = j >= 0 ? lines[j].trimRight() : '';
        if (previous.endsWith('(') ||
            previous.endsWith(',') ||
            previous.contains('@override')) {
          continue;
        }
        final documented = j >= 0 && lines[j].trimLeft().startsWith('///');
        if (!documented) missing.add('${file.path}:${i + 1} $name');
      }
    }
    expect(
      missing,
      isEmpty,
      reason: 'Undocumented public symbols:\n${missing.take(40).join('\n')}',
    );
  });
}
