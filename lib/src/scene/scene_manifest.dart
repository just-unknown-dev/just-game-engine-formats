/// The scene list: `scenes.json`.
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
