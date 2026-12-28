// Standalone regression check; no dependency on Flutter or package:test.
// Run from tool/api_snapshot with dart run bin/verify_modifiers.dart.
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:path/path.dart' as p;

import 'api_snapshot.dart';

Future<void> main() async {
  final fixturePath = p.absolute('test/modifier_fixture.dart');
  final collection = AnalysisContextCollection(includedPaths: [fixturePath]);
  final session = collection.contextFor(fixturePath).currentSession;
  final result = await session.getLibraryByUri(
    Uri.file(fixturePath).toString(),
  );
  if (result is! LibraryElementResult) {
    throw StateError('Unable to resolve modifier fixture: $result');
  }
  final snapshot = snapshotLibrary(result.element);
  final required = [
    'const Shape()',
    'const factory Shape.other()',
    'static const int count',
    'static int status',
    'final int width',
    'static int get current',
    'static set current(int value)',
    'static void refresh()',
    'set size(int value)',
    'static int get maxSize',
  ];
  final missing = required.where((entry) => !snapshot.contains(entry)).toList();
  if (missing.isNotEmpty) {
    stderr.writeln('Missing signature information: $missing\n$snapshot');
    exitCode = 1;
  } else {
    stdout.writeln('API modifier regression passed.');
  }
}
