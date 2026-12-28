// Checks that every relative link in the Markdown docs leads somewhere.
//
//   dart run tool/docs_links.dart        # exit 1 with the broken links
//
// It checks the file, and the heading after a `#`. Links to websites and links
// inside code blocks are left out.
import 'dart:io';

final _link = RegExp(r'\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)');
final _website = RegExp('^(https?|mailto):');

void main() {
  final files =
      Directory('.')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.md'))
          .where((f) => !RegExp(r'/(build|\.dart_tool)/').hasMatch(f.path))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  final broken = <String>[];
  for (final file in files) {
    for (final (number, line) in _textLines(file)) {
      for (final match in _link.allMatches(line)) {
        final raw = match.group(1)!;
        if (_website.hasMatch(raw)) continue;
        final [path, ...anchor] = raw.split('#');
        final target = path.isEmpty ? file.path : '${file.parent.path}/$path';
        final leads =
            FileSystemEntity.typeSync(target) != FileSystemEntityType.notFound;
        if (!leads ||
            anchor.isNotEmpty && !_anchors(File(target)).contains(anchor[0])) {
          broken.add('${file.path}:$number: $raw');
        }
      }
    }
  }
  if (broken.isEmpty) {
    stdout.writeln(
      '${files.length} Markdown files, every link leads somewhere.',
    );
    return;
  }
  stderr.writeln('${broken.length} broken link(s):');
  broken.forEach(stderr.writeln);
  exit(1);
}

/// The lines of [file] outside code blocks, with their numbers.
Iterable<(int, String)> _textLines(File file) sync* {
  var fenced = false;
  for (final (i, line) in file.readAsLinesSync().indexed) {
    if (line.trimLeft().startsWith('```')) {
      fenced = !fenced;
    } else if (!fenced) {
      yield (i + 1, line);
    }
  }
}

/// The anchors that GitHub gives the headings of [file].
Set<String> _anchors(File file) => {
  for (final (_, line) in _textLines(file))
    if (RegExp(r'^#+ ').hasMatch(line))
      line
          .replaceFirst(RegExp(r'^#+ '), '')
          .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!)
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^\p{L}\p{N}\s_-]', unicode: true), '')
          .replaceAll(' ', '-'),
};
