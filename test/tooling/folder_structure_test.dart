// Keeps the folders under lib/src/ as doc/architecture.md describes them: which
// folder may import which, and where part files stand.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

List<File> _dartFiles(Directory dir) => dir
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

/// Removes `//` and `///` lines so prose mentions of a symbol do not trip a
/// source-shape assertion.
String _codeOnly(String source) => source
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  test('public barrel exports only existing libraries', () {
    final barrel = File('lib/plotter.dart');
    expect(barrel.existsSync(), isTrue);
    final targets = RegExp(r"export\s+'([^']+)'")
        .allMatches(barrel.readAsStringSync())
        .map((m) => m.group(1)!)
        .toList();
    expect(targets, isNotEmpty);
    final missing = <String>[];
    for (final target in targets) {
      final resolved = File('lib/$target');
      if (!resolved.existsSync()) missing.add(target);
    }
    expect(missing, isEmpty, reason: 'broken barrel exports: $missing');
  });

  test('part graph is closed, single-parent and same-directory', () {
    final files = _dartFiles(Directory('lib'));
    final declared = <String>{};
    final parents = <String, List<String>>{};

    for (final file in files) {
      final source = file.readAsStringSync();
      for (final match in RegExp(
        r"^part\s+'([^']+)';",
        multiLine: true,
      ).allMatches(source)) {
        final uri = match.group(1)!;
        // All parts currently sit beside their library; a path here would
        // hide the ownership relationship and is disallowed by this guard.
        expect(
          uri.contains('/') || uri.contains('\\'),
          isFalse,
          reason: 'part URI must be same-directory: ${file.path} -> $uri',
        );
        final target = File('${file.parent.path}${Platform.pathSeparator}$uri');
        expect(target.existsSync(), isTrue, reason: 'missing part $uri');
        declared.add(target.path.replaceAll('\\', '/'));
      }
      for (final match in RegExp(
        r"^part of\s+'([^']+)';",
        multiLine: true,
      ).allMatches(source)) {
        final uri = match.group(1)!;
        final parent = File('${file.parent.path}${Platform.pathSeparator}$uri');
        expect(parent.existsSync(), isTrue, reason: 'missing library $uri');
        parents
            .putIfAbsent(file.path.replaceAll('\\', '/'), () => [])
            .add(parent.path.replaceAll('\\', '/'));
      }
    }

    final orphanParts = parents.keys
        .where((path) => !declared.contains(path))
        .toList();
    expect(orphanParts, isEmpty, reason: 'orphaned part files: $orphanParts');
    final multiParent = parents.entries
        .where((entry) => entry.value.length != 1)
        .map((entry) => entry.key)
        .toList();
    expect(multiParent, isEmpty, reason: 'multi-parent parts: $multiParent');
  });

  test('lib uses relative imports internally', () {
    final offenders = <String>[];
    for (final file in _dartFiles(Directory('lib'))) {
      if (RegExp(
        r"^import\s+'package:plotter/",
        multiLine: true,
      ).hasMatch(file.readAsStringSync())) {
        offenders.add(file.path);
      }
    }
    expect(offenders, isEmpty, reason: 'internal package: imports: $offenders');
  });

  test('series models carry no UI closures', () {
    final offenders = <String>[];
    final uiClosure = RegExp(
      r'ValueChanged\s*<|VoidCallback|WidgetBuilder|\bWidget\b'
      r'|\bfinal[^;]*\bFunction\s*\(',
    );
    for (final file in _dartFiles(Directory('lib/src/series'))) {
      if (uiClosure.hasMatch(_codeOnly(file.readAsStringSync()))) {
        offenders.add(file.path);
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'UI closures in the pure data layer: $offenders',
    );
  });

  test('shared geometry primitives live in a neutral module', () {
    final neutral = File('lib/src/rendering/drawing/geometry_helpers.dart');
    expect(neutral.existsSync(), isTrue);
    const primitives = <String>[
      'WorldLineClip? clipLineToWorldRect(',
      'MappedRun mapWorldCurve(',
      'SnapResult nearestOnWorldCurve(',
    ];
    for (final primitive in primitives) {
      final owners = <String>[];
      for (final file in _dartFiles(Directory('lib/src/rendering'))) {
        if (_codeOnly(file.readAsStringSync()).contains(primitive)) {
          owners.add(file.path.replaceAll('\\', '/'));
        }
      }
      expect(owners, <String>[
        'lib/src/rendering/drawing/geometry_helpers.dart',
      ], reason: '$primitive must have exactly one neutral owner; got $owners');
    }
  });

  test('geometry renderers do not import concrete sibling renderers', () {
    final offenders = <String>[];
    final dir = Directory('lib/src/rendering/series_renderers');
    for (final file in _dartFiles(dir)) {
      if (RegExp(
        r"^import\s+'[^']*_series_renderer\.dart';",
        multiLine: true,
      ).hasMatch(_codeOnly(file.readAsStringSync()))) {
        offenders.add(file.path);
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'renderer-to-renderer coupling: $offenders',
    );
  });

  test('lib/src obeys the 8-band L0..L7 layering DAG and file-level acyclicity', () {
    const bandOf = <String, int>{
      'core': 0,
      'config': 1,
      'style': 1,
      'series': 1,
      'annotation': 1,
      'parsing': 2,
      'l10n': 2,
      'frame': 3,
      'rendering': 4,
      'sampling': 5,
      'state': 6,
      'widgets': 7,
    };

    const allowedContractRing = <String>{
      'lib/src/rendering/annotations/annotation_painter.dart',
      'lib/src/rendering/chrome_renderer.dart',
      'lib/src/rendering/interfaces/plot_renderers.dart',
      'lib/src/rendering/interfaces/series_renderer.dart',
      'lib/src/rendering/interfaces/series_sample_context.dart',
      'lib/src/rendering/pan_zoom.dart',
      'lib/src/rendering/plot_render_context.dart',
      'lib/src/rendering/resolved_config.dart',
    };

    final srcDir = Directory('lib/src');
    final topDirs = srcDir
        .listSync()
        .whereType<Directory>()
        .map((d) => d.path.replaceAll('\\', '/').split('/').last)
        .toSet();
    expect(
      topDirs.difference(bandOf.keys.toSet()),
      isEmpty,
      reason: 'Unclassified top-level directories under lib/src/',
    );
    expect(
      bandOf.keys.toSet().difference(topDirs),
      isEmpty,
      reason: 'Missing expected directories under lib/src/',
    );

    final files = _dartFiles(srcDir);
    final tripleUnderscore = files
        .map((f) => f.path.replaceAll('\\', '/'))
        .where((p) => p.contains('___'))
        .toList();
    expect(
      tripleUnderscore,
      isEmpty,
      reason: 'Triple-underscore filenames are forbidden: $tripleUnderscore',
    );

    final fileGraph = <String, Set<String>>{};
    final dirGraph = <String, Set<String>>{
      for (final d in topDirs) d: <String>{},
    };
    final upwardEdges = <String>[];
    final forbiddenConfigEdges = <String>[];

    final directivePattern = RegExp(
      r"^(?:import|export)\s+'([^']+)';?",
      multiLine: true,
    );
    final partOfPattern = RegExp(r"^part of\s+'", multiLine: true);

    for (final file in files) {
      final srcPath = file.path.replaceAll('\\', '/');
      final raw = file.readAsStringSync();
      if (partOfPattern.hasMatch(_codeOnly(raw))) continue;

      final srcParts = srcPath.split('/');
      final srcTopDir = srcParts[2];
      final srcBand = bandOf[srcTopDir]!;
      final targets = fileGraph.putIfAbsent(srcPath, () => <String>{});

      for (final m in directivePattern.allMatches(_codeOnly(raw))) {
        final uri = m.group(1)!;
        if (uri.startsWith('dart:') || uri.startsWith('package:')) continue;

        final resolvedUri = Uri(path: srcPath).resolve(uri);
        final tgtPath = resolvedUri.path;
        if (!tgtPath.startsWith('lib/src/')) continue;

        targets.add(tgtPath);
        final tgtTopDir = tgtPath.split('/')[2];
        final tgtBand = bandOf[tgtTopDir];
        expect(
          tgtBand,
          isNotNull,
          reason: '$srcPath imports unknown lib/src folder via $tgtPath',
        );

        if (tgtBand! > srcBand) {
          upwardEdges.add('$srcPath (L$srcBand) -> $tgtPath (L$tgtBand)');
        }
        if (srcTopDir == 'config' && tgtTopDir == 'series') {
          forbiddenConfigEdges.add('$srcPath -> $tgtPath');
        }
        if (srcTopDir != tgtTopDir) {
          dirGraph[srcTopDir]!.add(tgtTopDir);
        }
      }
    }

    expect(
      upwardEdges,
      isEmpty,
      reason: 'Upward band dependencies found: $upwardEdges',
    );
    expect(
      forbiddenConfigEdges,
      isEmpty,
      reason: 'config/ must not depend on series/: $forbiddenConfigEdges',
    );

    List<List<String>> findSccs(Map<String, Set<String>> graph) {
      var index = 0;
      final indices = <String, int>{};
      final lowlink = <String, int>{};
      final stack = <String>[];
      final onStack = <String>{};
      final sccs = <List<String>>[];

      void strongConnect(String v) {
        indices[v] = index;
        lowlink[v] = index;
        index++;
        stack.add(v);
        onStack.add(v);

        for (final w in graph[v] ?? const <String>{}) {
          if (!indices.containsKey(w)) {
            strongConnect(w);
            lowlink[v] = math.min(lowlink[v]!, lowlink[w]!);
          } else if (onStack.contains(w)) {
            lowlink[v] = math.min(lowlink[v]!, indices[w]!);
          }
        }

        if (lowlink[v] == indices[v]) {
          final comp = <String>[];
          while (true) {
            final w = stack.removeLast();
            onStack.remove(w);
            comp.add(w);
            if (w == v) break;
          }
          if (comp.length > 1) sccs.add(comp);
        }
      }

      for (final node in graph.keys.toList()..sort()) {
        if (!indices.containsKey(node)) strongConnect(node);
      }
      return sccs;
    }

    final dirSccs = findSccs(dirGraph);
    expect(
      dirSccs,
      isEmpty,
      reason: 'Directory-level cycles found under lib/src/: $dirSccs',
    );

    final fileSccs = findSccs(fileGraph);
    final unexpectedSccs = fileSccs
        .where((scc) => scc.toSet().difference(allowedContractRing).isNotEmpty)
        .toList();
    expect(
      unexpectedSccs,
      isEmpty,
      reason:
          'Unexpected file-level cycles outside the L4 contract ring: $unexpectedSccs',
    );
  });
}
