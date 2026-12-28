// Prints one line per public declaration reachable from
// `package:plotter/plotter.dart`, with its signature, and one indented line per
// public member. Members marked @internal / @visibleForTesting are not part of
// the API and are left out.
//
// Not run directly: use `dart run tool/public_api.dart` (check) or
// `dart run tool/public_api.dart --update` (rewrite tool/public_api.txt).
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:path/path.dart' as p;

bool _public(Element e) {
  final name = e.name;
  if (name == null || name.startsWith('_')) return false;
  return !e.metadata.hasInternal && !e.metadata.hasVisibleForTesting;
}

String _one(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// Analyzer displayString includes types and parameter names but omits
/// declaration modifiers. These change what consumers can compile and how
/// they can implement or subclass the public element.
String _signature(Element e) {
  final modifiers = <String>[];
  if (e is ConstructorElement) {
    if (e.isExternal) modifiers.add('external');
    if (e.isConst) modifiers.add('const');
    if (e.isFactory) modifiers.add('factory');
  } else if (e is VariableElement) {
    if (e is FieldElement && e.isStatic) modifiers.add('static');
    if (e is FieldElement && e.isAbstract) modifiers.add('abstract');
    if (e.isLate) modifiers.add('late');
    if (e.isConst) {
      modifiers.add('const');
    } else if (e.isFinal) {
      modifiers.add('final');
    }
  } else if (e is ExecutableElement) {
    if (e.isStatic && e.enclosingElement is InstanceElement) {
      modifiers.add('static');
    }
    if (e.isExternal) modifiers.add('external');
    if (e.isAbstract) modifiers.add('abstract');
  }
  return _one([...modifiers, e.displayString()].join(' '));
}

/// `class A extends B with M implements I, J`, which `displayString` omits.
String _header(Element e) {
  final head = _signature(e);
  if (e is! InterfaceElement) return head;
  final parts = <String>[head];
  if (e is ClassElement || e is EnumElement) {
    // displayString already shows `extends`; add the rest.
    if (e.mixins.isNotEmpty) {
      parts.add('with ${e.mixins.map((t) => t.getDisplayString()).join(', ')}');
    }
  }
  if (e.interfaces.isNotEmpty) {
    parts.add(
      'implements ${e.interfaces.map((t) => t.getDisplayString()).join(', ')}',
    );
  }
  return _one(parts.join(' '));
}

Future<void> main(List<String> args) async {
  final root = p.normalize(p.absolute(args.isEmpty ? '.' : args.first));
  final collection = AnalysisContextCollection(includedPaths: [root]);
  final session = collection
      .contextFor(p.join(root, 'lib', 'plotter.dart'))
      .currentSession;
  final result = await session.getLibraryByUri('package:plotter/plotter.dart');
  final library = (result as dynamic).element as LibraryElement;

  stdout.writeln(snapshotLibrary(library));
}

/// Generates the manifest for an already resolved public library.
String snapshotLibrary(LibraryElement library) {
  final out = <String>[];
  final entries = library.exportNamespace.definedNames2.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  for (final entry in entries) {
    final e = entry.value;
    if (!_public(e)) continue;
    out.add(_header(e));
    final members = <Element>[];
    if (e is InterfaceElement) {
      members
        ..addAll(e.constructors)
        ..addAll(e.fields.where((f) => f.isOriginDeclaration))
        ..addAll(e.getters.where((g) => g.isOriginDeclaration))
        ..addAll(e.setters.where((s) => s.isOriginDeclaration))
        ..addAll(e.methods);
    } else if (e is ExtensionElement) {
      members
        ..addAll(e.fields.where((f) => f.isOriginDeclaration))
        ..addAll(e.getters.where((g) => g.isOriginDeclaration))
        ..addAll(e.setters.where((s) => s.isOriginDeclaration))
        ..addAll(e.methods);
    }
    final lines =
        <(String, String)>[
          for (final m in members)
            if (_public(m)) (m.name ?? '', '  ${_signature(m)}'),
        ]..sort((a, b) {
          final byName = a.$1.compareTo(b.$1);
          return byName != 0 ? byName : a.$2.compareTo(b.$2);
        });
    out.addAll(lines.map((l) => l.$2));
  }
  return out.join('\n');
}
