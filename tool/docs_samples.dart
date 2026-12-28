// Checks that every Dart sample in the docs compiles, and draws the plots and
// series that they show.
//
//   dart run tool/docs_samples.dart          # exit 1 with the errors
//   dart run tool/docs_samples.dart --keep   # leave the generated files
//
// Takes the ```dart blocks of README.md and doc/, and those in the comments of
// lib/. A block may hold imports, declarations, statements and widgets, in any
// order: declarations go to the top of a file, the rest into a function. The
// names that samples share, such as `controller` and `spec`, come from
// [_shared]. A block that is only a sketch starts with ```dart sketch.
import 'dart:io';

const _shared = '''
// ignore_for_file: type=lint, unused_element, unused_import
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

late BuildContext context;
late PlotController controller;
late PlotSpec spec;
late PlotFrame frame;
late ResolvedConfig config;
late List<SampledPoint> samples;
late MathParser parser;
late AnimationController animation;
late ui.Image image;

class MySeries extends PlotSeries {
  MySeries([this.value = 1]) : super(label: 'mine');
  final double value;
  @override
  List<Object?> get props => [value, ...baseProps];
}

class MyRenderer extends SeriesRenderer {
  @override
  void render(Canvas canvas, PlotRenderContext ctx, SampledSeries sampled,
      Color color) {}
}

class MyGrid extends GridChromeRenderer {
  const MyGrid();
}

class MyLabels extends LabelChromeRenderer {
  const MyLabels();
}

/// Stands for the widget of a LaTeX package.
class Math extends StatelessWidget {
  const Math.tex(this.latex, {this.textStyle});
  final String latex;
  final TextStyle? textStyle;
  @override
  Widget build(BuildContext context) => Text(latex);
}

const pi = math.pi;
void setState(void Function() change) => change();
''';

/// The start of a test that draws what each sample shows.
const _draw = '''
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'shared.dart' hide pi;
Future<void> draw(
  WidgetTester tester,
  Future<void> Function(void Function(Object?) show) sample,
) async {
  controller = PlotController();
  addTearDown(controller.dispose);
  parser = MathParser();
  spec = PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]);
  config = ResolvedConfig();
  animation = AnimationController(vsync: tester);
  addTearDown(animation.dispose);
  image = await tester.runAsync(() => createTestImage()) as ui.Image;
  await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
    context = c;
    return const SizedBox();
  })));
  final shown = <Object?>[];
  await sample(shown.add);
  for (final value in shown) {
    if (value is! Widget && value is! PlotSeries) continue;
    // Names in a series alone stand for parameters that the plot would give.
    final parameters = <String, double>{};
    while (true) {
      final widget = value is PlotSeries
          ? Plot(
              spec: PlotSpec(series: [value]),
              parameters: PlotParameters.from(parameters),
            )
          : value as Widget;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(child: SizedBox(width: 600, height: 400, child: widget)),
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      String? problem;
      for (final plot in tester.widgetList<Plot>(find.byType(Plot))) {
        final frame = await plot.sampler.sample(PlotSampleRequest(
          spec: plot.spec,
          config: ResolvedConfig(renderers: plot.renderers),
          parameters: plot.parameters,
          panZoom: const PanZoom(),
          size: const Size(600, 400),
          revision: 1,
        ));
        problem ??= frame.diagnostic?.message;
      }
      await tester.pumpWidget(const SizedBox());
      final name = RegExp('"(\\\\w+)" has no value').firstMatch(problem ?? '');
      if (value is Widget || name == null || parameters.length > 9) {
        expect(problem, isNull);
        break;
      }
      parameters[name[1]!] = 1;
    }
  }
}
''';

const _imports = '''
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
''';

final class _Sample {
  _Sample(this.path, this.line, this.code);

  final String path;
  final int line;
  final String code;
}

Future<void> main(List<String> args) async {
  final samples = [for (final path in _files()) ..._samplesOf(path)]
      .where((sample) => !sample.code.trimLeft().startsWith('// Not complete'));

  final out = Directory('.dart_tool/docs_samples');
  if (out.existsSync()) out.deleteSync(recursive: true);
  out.createSync(recursive: true);
  File('${out.path}/shared.dart').writeAsStringSync(_shared);
  // Each generated line remembers the line of the docs that it comes from.
  final origins = <String, List<String?>>{};
  final drawn = <String, _Sample>{};
  for (final (i, sample) in samples.indexed) {
    final file = 'sample_$i.dart';
    final (:code, :lines, :isDrawn) = _compose(sample);
    File('${out.path}/$file').writeAsStringSync(code);
    origins[file] = lines;
    if (isDrawn) drawn[file] = sample;
  }
  final names = [for (final file in drawn.keys) file.split('.').first];
  final test = StringBuffer()
    ..writeAll([for (final name in names) "import '$name.dart' as $name;\n"])
    ..writeln('$_draw\nvoid main() {')
    ..writeAll([
      for (final (i, sample) in drawn.values.indexed)
        "  testWidgets('${sample.path}:${sample.line}', "
            '(t) => draw(t, ${names[i]}.sample));\n',
    ])
    ..writeln('}');
  File('${out.path}/draw_test.dart').writeAsStringSync('$test');

  final result = await Process.run('dart', [
    'analyze',
    '--format=machine',
    out.path,
  ], runInShell: Platform.isWindows);
  final errors = <String>{};
  for (final line in '${result.stdout}${result.stderr}'.split('\n')) {
    final parts = line.split('|');
    if (parts.length < 8 || parts.first != 'ERROR') continue;
    final file = parts[3].split(RegExp(r'[/\\]')).last;
    final at = origins[file]?[int.parse(parts[4]) - 1];
    errors.add('${at ?? file}: ${parts.sublist(7).join('|')}');
  }
  if (errors.isEmpty) {
    final result = await Process.run('flutter', [
      'test',
      '--reporter=failures-only',
      '${out.path}/draw_test.dart',
    ], runInShell: Platform.isWindows);
    if (result.exitCode != 0) errors.add('${result.stdout}');
  }
  if (!args.contains('--keep')) out.deleteSync(recursive: true);
  if (errors.isEmpty) {
    stdout.writeln(
      '${origins.length} samples in the docs compile, and the '
      '${drawn.length} that show a plot can be drawn.',
    );
    return;
  }
  stderr.writeln('${errors.length} error(s) in the samples:');
  errors.forEach(stderr.writeln);
  exit(1);
}

Iterable<String> _files() sync* {
  yield 'README.md';
  for (final (dir, end) in [('doc', '.md'), ('lib', '.dart')]) {
    yield* Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .map((file) => file.path)
        .where((path) => path.endsWith(end))
        .toList()
      ..sort();
  }
}

Iterable<_Sample> _samplesOf(String path) sync* {
  final inCode = path.endsWith('.dart');
  final comment = RegExp(r'^\s*/// ?');
  List<String>? block;
  var start = 0;
  for (final (i, raw) in File(path).readAsLinesSync().indexed) {
    final line = inCode ? raw.replaceFirst(comment, '') : raw;
    if (block == null) {
      if (line.trim() == '```dart' && (!inCode || raw.contains('///'))) {
        block = [];
        start = i + 2;
      }
    } else if (line.trim() == '```') {
      yield _Sample(path, start, block.join('\n'));
      block = null;
    } else {
      block.add(line);
    }
  }
}

/// A file that holds [sample], and for each of its lines the place in the docs.
/// `isDrawn` tells whether it only shows widgets and series, so that running it
/// has no other effect.
({String code, List<String?> lines, bool isDrawn}) _compose(_Sample sample) {
  final imports = <(int, String)>[];
  final declarations = <(int, String)>[];
  final statements = <(int, String)>[];
  for (final (line, text) in _chunks(sample.code)) {
    if (RegExp(r'^import\s', multiLine: true).hasMatch(text)) {
      imports.add((line, text));
    } else if (_isDeclaration(text)) {
      declarations.add((line, text));
    } else {
      statements.add((line, text.endsWith(';') ? text : '$text;'));
    }
  }
  final shown = [for (final (_, text) in statements) _shown(text)];
  final isDrawn =
      shown.any((text) => text != null) &&
      statements.indexed.every(
        (s) => shown[s.$1] != null || _local.hasMatch(s.$2.$2),
      );

  final code = StringBuffer();
  final lines = <String?>[];
  void add(String text, [int? line]) {
    for (final (i, part) in text.trimRight().split('\n').indexed) {
      code.writeln(part);
      lines.add(
        line == null ? null : '${sample.path}:${sample.line + line + i}',
      );
    }
  }

  add('// ignore_for_file: type=lint, unused_import, unused_local_variable');
  add(_imports);
  final declared = {
    for (final (_, text) in declarations)
      ?RegExp(r'\b(?:class|enum|mixin|typedef) (\w+)')
          .firstMatch(text)
          ?.group(1),
  };
  final hidden = declared.isEmpty ? '' : ' hide ${declared.join(', ')}';
  add("import 'shared.dart'$hidden;");
  if (!sample.code.contains("import 'package:material_ui/material_ui.dart'")) {
    add("import 'package:material_ui/material_ui.dart';");
  }
  if (!sample.code.contains("import 'package:plotter/plotter.dart'")) {
    add("import 'package:plotter/plotter.dart';");
  }
  for (final (line, text) in imports) {
    add(text, line);
  }
  for (final (line, text) in declarations) {
    add(text, line);
  }
  add('Future<void> sample(void Function(Object?) show) async {');
  for (final (i, (line, text)) in statements.indexed) {
    add(shown[i] ?? text, line);
  }
  add('}');
  return (code: '$code', lines: lines, isDrawn: isDrawn);
}

/// A statement that only names a value.
final _local = RegExp(r'^\s*(?://.*\n\s*)*(?:final|const|var)\s');

/// [statement] with its value handed to `show`, when it only makes a value, as
/// `Plot(…);` does. Null for any other statement.
String? _shown(String statement) {
  final match = RegExp(
    r'^((?:\s*//.*\n)*\s*)((?:const\s+)?[A-Z]\w*(?:\.\w+)?\([^]*\));$',
  ).firstMatch(statement);
  return match == null ? null : '${match[1]}show(${match[2]});';
}

bool _isDeclaration(String text) => RegExp(
  r'^(?:@\w+(?:\([^)]*\))?\s+)*'
  r'(?:(?:abstract|sealed|base|final|interface)\s+)*'
  r'(?:class|enum|mixin|extension|typedef)\s'
  r'|^void\s+main\s*\(',
).hasMatch(text.replaceAll(RegExp(r'^\s*//.*\n', multiLine: true), '').trim());

/// The parts of [code] that stand on their own, each with its first line.
Iterable<(int, String)> _chunks(String code) sync* {
  final lines = code.split('\n');
  final chunk = <String>[];
  var start = 0;
  var depth = 0;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (chunk.isEmpty) {
      if (line.trim().isEmpty) continue;
      start = i;
    }
    chunk.add(line);
    final bare = _withoutTextAndComments(line);
    depth +=
        RegExp(r'[(\[{]').allMatches(bare).length -
        RegExp(r'[)\]}]').allMatches(bare).length;
    if (depth > 0) continue;
    final end = bare.trimRight();
    final next = i + 1 < lines.length ? lines[i + 1].trimLeft() : '';
    final goesOn = next.startsWith(
      RegExp(r'\.(?!\.\.)|\?|:|=>|&&|\|\||else\b|\{'),
    );
    final isEnd =
        end.endsWith(';') ||
        (end.endsWith('}') && !goesOn) ||
        (end.endsWith(')') && !goesOn && !end.trimLeft().startsWith('@'));
    if (isEnd) {
      yield (start, chunk.join('\n'));
      chunk.clear();
      depth = 0;
    }
  }
  final rest = chunk.join('\n');
  if (_withoutTextAndComments(rest).trim().isNotEmpty) yield (start, rest);
}

String _withoutTextAndComments(String line) => line
    .replaceAll(RegExp(r"'(?:\\.|[^'\\])*'"), "''")
    .replaceAll(RegExp(r'"(?:\\.|[^"\\])*"'), '""')
    .replaceAll(RegExp(r'//.*$', multiLine: true), '');
