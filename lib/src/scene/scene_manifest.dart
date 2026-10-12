/// The scene list (`scenes.json`) and the rules for scene names.
library;

import 'dart:convert';

/// `assets/scenes/scenes.json`: the scenes the game plays, in order.
///
/// ```json
/// {"scenes": ["level_01", "level_02"]}
/// ```
///
/// The first is where the shipped game starts. A scene left out of the list
/// stays on disk, unlisted.
abstract final class SceneManifest {
  /// Where scenes live, from the project's root.
  static const String directory = 'assets/scenes';

  /// The list's path, from the project's root.
  static const String path = 'assets/scenes/scenes.json';

  /// The file a scene called [name] is saved in, from the project's root.
  static String scenePath(String name) => '$directory/$name.scene.json';

  /// The names [text] lists. Text that is not JSON, or not an object, lists
  /// none; entries that are not strings are skipped.
  static List<String> parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return [];
    }
    if (json is! Map) return [];
    final scenes = json['scenes'];
    if (scenes is! List) return [];
    return [
      for (final s in scenes)
        if (s is String) s,
    ];
  }

  /// The list's text for [names]: JSON indented by two spaces, with no
  /// newline at the end — what the editor writes.
  static String encode(List<String> names) =>
      const JsonEncoder.withIndent('  ').convert({'scenes': names});
}

/// The rules for a scene's name: a Dart identifier that is not a keyword,
/// unique ignoring case.
abstract final class SceneNames {
  static final RegExp _shape = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$');

  /// Why [name] can't be a new scene's name, or null when it can. [existing]
  /// is compared ignoring case, to catch near-duplicates.
  static String? problem(String name, {Iterable<String> existing = const []}) {
    if (name.isEmpty) return 'Scene name cannot be empty.';
    if (!_shape.hasMatch(name)) {
      return 'Must start with a letter or underscore and contain only '
          'letters, digits, and underscores.';
    }
    if (dartKeywords.contains(name)) {
      return '"$name" is a reserved Dart keyword.';
    }
    final lower = name.toLowerCase();
    if (existing.any((e) => e.toLowerCase() == lower)) {
      return 'A scene named "$name" already exists.';
    }
    return null;
  }

  /// A free name for the next scene, after [after] (the last of [existing]
  /// when null): `level_03` → `level_04`, `cave` → `cave_2`, and `level_01`
  /// when there are none.
  static String suggest(List<String> existing, {String? after}) {
    final taken = {for (final n in existing) n.toLowerCase()};
    String free(String stem, int from, int width) {
      for (var i = from; ; i++) {
        final name = '$stem${i.toString().padLeft(width, '0')}';
        if (!taken.contains(name.toLowerCase())) return name;
      }
    }

    final last = after ?? (existing.isEmpty ? null : existing.last);
    if (last == null) return free('level_', 1, 2);
    final numbered = RegExp(r'^(.*?)(\d+)$').firstMatch(last);
    final digits = numbered?.group(2);
    // A number too long to count on exactly (on the web, past 2^53) is
    // treated as part of the name.
    if (numbered == null || digits!.length > 15) return free('${last}_', 2, 1);
    return free(numbered.group(1)!, int.parse(digits) + 1, digits.length);
  }

  /// Dart's reserved and built-in words, which a scene can't be called.
  static const Set<String> dartKeywords = {
    'abstract', 'as', 'assert', 'async', 'await', 'base', 'break', 'case', //
    'catch', 'class', 'const', 'continue', 'covariant', 'default', //
    'deferred', 'do', 'dynamic', 'else', 'enum', 'export', 'extends', //
    'extension', 'external', 'factory', 'false', 'final', 'finally', 'for', //
    'Function', 'get', 'hide', 'if', 'implements', 'import', 'in', //
    'interface', 'is', 'late', 'library', 'mixin', 'new', 'null', 'of', 'on', //
    'operator', 'part', 'required', 'rethrow', 'return', 'sealed', 'set', //
    'show', 'static', 'super', 'switch', 'sync', 'this', 'throw', 'true', //
    'try', 'type', 'typedef', 'var', 'void', 'when', 'while', 'with', 'yield',
  };
}
