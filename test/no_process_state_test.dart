// Guards against process-wide mutable state in the formats.
//
// The formats are shared by every engine in a process, so a static field
// that is not const must be immutable. This test finds every such field
// under lib/ and fails on any that is not on the list below, each with why
// it is safe. (The same guard as just_game_engine's
// test/no_process_state_test.dart.) It reads lib/ from disk, so it runs on
// the VM only.
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

/// `path:field` → why it may be static.
const Map<String, String> _allowed = {
  'migration/migration_hooks.dart:none': 'frozen, empty hooks',
  'scene/scene_names.dart:_shape': 'a RegExp',
  'scene/migrations/v0_to_v1.dart:_core':
      "the engine's own v0 rules; private, never written",
  'animator/animator_graph.dart:_indexes':
      'an Expando: per-graph index, weakly held',
  'animator/animator_graph.dart:_bases':
      "an Expando: each graph's base machine, weakly held",
  'animator/animator_machine.dart:_indexes':
      'an Expando: per-machine index, weakly held',
  'skeleton/humanoid_bone.dart:_byKey':
      "the enum's values by name, built once; private, never written",
};

/// Every `static` field under lib/src that is not `const`, as `path:name`.
Map<String, int> _staticFields() {
  final root = Directory('lib/src');
  final found = <String, int>{};
  for (final file in root.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart')) continue;
    final path = file.path
        .substring(root.path.length + 1)
        .replaceAll(r'\', '/');
    final lines = file.readAsLinesSync();
    var inComment = false;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.startsWith('/*')) inComment = true;
      if (inComment) {
        if (line.contains('*/')) inComment = false;
        continue;
      }
      final m = RegExp(
        r'^(?:@\w+(?:\([^)]*\))?\s+)*static\s+(.*)$',
      ).firstMatch(line);
      if (m == null) continue;
      var decl = m.group(1)!;
      for (var j = i + 1; j < lines.length && !_ends(decl); j++) {
        decl += ' ${lines[j].trim()}';
      }
      final name = _fieldName(decl);
      if (name != null) found['$path:$name'] = i + 1;
    }
  }
  return found;
}

bool _ends(String decl) =>
    decl.contains(';') || decl.contains('=') || decl.contains('{');

/// The field [decl] declares — the text after `static` — or null when it is
/// a constant, a method, a getter or a setter.
String? _fieldName(String decl) {
  if (RegExp(r'^const\b').hasMatch(decl)) return null;
  if (RegExp(
    r'(^|\s)(get|set|operator)\s',
  ).hasMatch(decl.split(RegExp(r'[=(;{]')).first)) {
    return null;
  }
  var depth = 0; // Inside <...>.
  for (var k = 0; k < decl.length; k++) {
    final c = decl[k];
    if (c == '<') depth++;
    if (c == '>' && k > 0 && decl[k - 1] != '=') depth--;
    if (depth > 0) continue;
    if (c == '(') {
      // A parameter list follows the name (or a method's type parameters);
      // a record type or a Function type's parameters do not.
      final before = decl.substring(0, k).trimRight();
      final word = RegExp(r'(\w+)$').firstMatch(before)?.group(1);
      if (before.endsWith('>') || (word != null && word != 'Function')) {
        final head = before.endsWith('>')
            ? before
            : before.substring(0, before.length - word!.length).trimRight();
        // `Future<T> Function(...)` field types end in `Function`.
        if (!head.endsWith('Function')) return null;
      }
    }
    if (c == '=' && k + 1 < decl.length && decl[k + 1] == '>') return null;
    if (c == '=' || c == ';') {
      return RegExp(r'(\w+)\s*$').firstMatch(decl.substring(0, k))?.group(1);
    }
    if (c == '{') return null;
  }
  return null;
}

void main() {
  test('lib/ holds no process-wide mutable state', () {
    final unexpected = [
      for (final MapEntry(key: field, value: line) in _staticFields().entries)
        if (!_allowed.containsKey(field)) '$field (line $line)',
    ];
    expect(
      unexpected,
      isEmpty,
      reason:
          'A static field that is not const is shared by every engine in the '
          'process. Keep per-engine state in EngineContext (a registry, or '
          'context.slot for a package), per-world state in World; or, if it '
          'truly is immutable, add it to the list in this test with why.',
    );
  });

  test('every allowed field still exists', () {
    final fields = _staticFields();
    expect(
      [
        for (final field in _allowed.keys)
          if (!fields.containsKey(field)) field,
      ],
      isEmpty,
      reason: 'take a field off the list when it goes',
    );
  });

  test('the scanner tells fields from methods', () {
    expect(_fieldName('final Vector3 _scratch = Vector3.zero();'), '_scratch');
    expect(_fieldName('int _next = 0;'), '_next');
    expect(_fieldName('Engine? _instance;'), '_instance');
    expect(
      _fieldName(
        'Future<String> Function(String path) readText = _fromBundle;',
      ),
      'readText',
    );
    expect(
      _fieldName('final List<(String, TileShape)> _shapes = ['),
      '_shapes',
    );
    expect(_fieldName('const int current = 7;'), isNull);
    expect(_fieldName('FieldDefinition _d<T extends Component>('), isNull);
    expect(_fieldName('(double, double)? _bounds(Map m) {'), isNull);
    expect(_fieldName('bool isVirtual(String path) =>'), isNull);
    expect(_fieldName('Vector3 get up => Vector3(0, 1, 0);'), isNull);
    expect(_fieldName('void join(String a, {String b = ""}) {'), isNull);
  });
}
