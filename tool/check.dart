// Runs everything that has to pass before a change is ready:
//
//   dart run tool/check.dart
//
// It prints one line for each check, and the output of those that fail.
import 'dart:io';

typedef _Check = ({String name, List<String> command, String directory});

const List<_Check> _checks = [
  (
    name: 'Format',
    command: [
      'dart',
      'format',
      '--output=none',
      '--set-exit-if-changed',
      'lib',
      'test',
      'benchmark',
      'example',
      'tool',
    ],
    directory: '.',
  ),
  (
    name: 'Analyzer',
    command: ['flutter', 'analyze', '--fatal-infos'],
    directory: '.',
  ),
  (name: 'Tests', command: ['flutter', 'test'], directory: '.'),
  (
    name: 'Tests of the example',
    command: ['flutter', 'test'],
    directory: 'example',
  ),
  (
    name: 'Public API',
    command: ['dart', 'run', 'tool/public_api.dart'],
    directory: '.',
  ),
  (
    name: 'Tests of the API tool',
    command: ['dart', 'run', 'bin/verify_modifiers.dart'],
    directory: 'tool/api_snapshot',
  ),
  (
    name: 'Links in the docs',
    command: ['dart', 'run', 'tool/docs_links.dart'],
    directory: '.',
  ),
  (
    name: 'Samples in the docs',
    command: ['dart', 'run', 'tool/docs_samples.dart'],
    directory: '.',
  ),
  (
    name: 'API reference',
    command: ['dart', 'doc', '--output', 'build/api_reference'],
    directory: '.',
  ),
];

Future<void> main() async {
  if (!File('lib/plotter.dart').existsSync()) {
    stderr.writeln('Run this from the folder of the package.');
    exit(2);
  }
  var failed = 0;
  for (final check in _checks) {
    final [executable, ...arguments] = check.command;
    final result = await Process.run(
      executable,
      arguments,
      workingDirectory: check.directory,
      runInShell: true,
    );
    final output = '${result.stdout}${result.stderr}'.trim();
    // `dart doc` also succeeds when a [reference] leads nowhere.
    final ok =
        result.exitCode == 0 &&
        !(arguments.first == 'doc' && output.contains('warning:'));
    stdout.writeln('${ok ? 'ok    ' : 'FAILED'}  ${check.name}');
    if (!ok) {
      failed++;
      stdout.writeln('$output\n');
    }
  }
  stdout.writeln(
    failed == 0 ? '\nEverything passes.' : '\n$failed failed, see above.',
  );
  exit(failed == 0 ? 0 : 1);
}
