// Checks (default) or rewrites (`--update`) tool/public_api.txt, the snapshot of
// everything `package:plotter/plotter.dart` exports.
//
// The snapshot makes API changes deliberate: a rename, a removed member, a
// changed parameter name or type, or an accidental new export fails the check
// until the snapshot is regenerated and the diff reviewed (and CHANGELOG.md
// updated for anything breaking).
//
//   dart run tool/public_api.dart            # exit 1 on drift, prints the diff
//   dart run tool/public_api.dart --update   # accept the current API
import 'dart:io';

const _snapshot = 'tool/public_api.txt';

Future<String?> generate() async {
  final get = await Process.run('dart', [
    'pub',
    'get',
  ], workingDirectory: 'tool/api_snapshot');
  if (get.exitCode != 0) {
    stderr.writeln('dart pub get failed in tool/api_snapshot:\n${get.stderr}');
    return null;
  }
  final run = await Process.run('dart', [
    'run',
    'bin/api_snapshot.dart',
    Directory.current.path,
  ], workingDirectory: 'tool/api_snapshot');
  if (run.exitCode != 0) {
    stderr.writeln('api_snapshot failed:\n${run.stderr}');
    return null;
  }
  return '${(run.stdout as String).trimRight()}\n';
}

void main(List<String> args) async {
  if (!File('lib/plotter.dart').existsSync()) {
    stderr.writeln('Run from the package root.');
    exit(2);
  }
  final current = await generate();
  if (current == null) exit(2);

  if (args.contains('--update')) {
    File(_snapshot).writeAsStringSync(current);
    stdout.writeln(
      'Wrote $_snapshot (${current.split('\n').length - 1} lines).',
    );
    return;
  }

  final file = File(_snapshot);
  if (!file.existsSync()) {
    stderr.writeln('$_snapshot is missing; run with --update.');
    exit(1);
  }
  final expected = file.readAsStringSync();
  if (expected == current) {
    stdout.writeln('Public API matches $_snapshot.');
    return;
  }
  final old = expected.split('\n').toSet();
  final now = current.split('\n').toSet();
  final removed = expected.split('\n').where((l) => !now.contains(l)).toList();
  final added = current.split('\n').where((l) => !old.contains(l)).toList();
  stderr.writeln(
    'Public API changed (${removed.length} lines removed, ${added.length} added).',
  );
  for (final l in removed.take(60)) {
    stderr.writeln('- $l');
  }
  for (final l in added.take(60)) {
    stderr.writeln('+ $l');
  }
  if (removed.length > 60 || added.length > 60) {
    stderr.writeln('... (truncated)');
  }
  stderr.writeln(
    'If this is intended, run `dart run tool/public_api.dart --update`, '
    'review the diff of $_snapshot, and note breaking changes in CHANGELOG.md.',
  );
  exit(1);
}
