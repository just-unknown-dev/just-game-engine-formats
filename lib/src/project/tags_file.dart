/// The project's tags file: `assets/project/tags.json`.
library;

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

/// One tag in `assets/project/tags.json`.
final class TagEntry {
  /// The tag [name], drawn in [color] (ARGB) when it has one.
  const TagEntry(this.name, {this.color, this.description = ''});

  /// What entities are tagged with.
  final String name;

  /// Its colour in the editor, as 0xAARRGGBB; null to pick one from the
  /// name.
  final int? color;

  /// What it is for.
  final String description;

  /// The entry as the file holds it.
  Map<String, dynamic> toJson() => {
    'name': name,
    'color': ?color,
    if (description.isNotEmpty) 'description': description,
  };
}

/// `assets/project/tags.json`: the project's tags —
/// `{version, tags: [...]}`, or the oldest form, a bare list; a tag as
/// `{name, color?, description?}` or a bare name.
///
/// The one reader and writer of the file: the engine's `TagLibrary`, the
/// editor and `just game check` all read it through [read], so they agree
/// on every file.
abstract final class TagsFile {
  /// Where it is, from the project's root.
  static const String path = 'assets/project/tags.json';

  /// The format the engine writes.
  static const int formatVersion = 1;

  /// The version [json] declares; [formatVersion] when it declares none.
  /// Throws a [FormatException] when `version` is not a whole number from
  /// 0 up.
  static int versionOf(Map json) => readFormatVersion(
    json,
    'version',
    kind: 'tag library',
    missing: formatVersion,
  );

  /// The tags in [json], decoded JSON, in order: names trimmed, entries
  /// without a name skipped, and a name listed again read once, the first
  /// time ([problems] reports both). A colour that is not a whole number,
  /// or a description that is not text, is read as none.
  ///
  /// Throws [UnsupportedFormatVersionException] for a file from a newer
  /// engine, and a [FormatException] when its `version` is not a whole
  /// number.
  static List<TagEntry> read(Object? json) {
    if (json is Map) {
      final version = versionOf(json);
      if (version > formatVersion) {
        throw UnsupportedFormatVersionException(
          'tag library',
          version,
          formatVersion,
        );
      }
    }
    final list = json is Map ? json['tags'] : json;
    if (list is! List) return const [];
    final seen = <String>{};
    return [
      for (final item in list)
        if (_nameOf(item) case final name
            when name.isNotEmpty && seen.add(name))
          item is Map
              ? TagEntry(
                  name,
                  color: item['color'] is int ? item['color'] as int : null,
                  description: item['description'] is String
                      ? item['description'] as String
                      : '',
                )
              : TagEntry(name),
    ];
  }

  /// [tags] as the file holds them: `{version, tags}`, each tag as
  /// [TagEntry.toJson] writes it.
  static Map<String, dynamic> toJson(Iterable<TagEntry> tags) => {
    'version': formatVersion,
    'tags': [for (final t in tags) t.toJson()],
  };

  /// What is wrong with [json] as a tags file, for a person: entries
  /// [read] skips, and names used twice.
  static List<String> problems(Object? json) {
    final out = <String>[];
    final list = json is Map ? json['tags'] : json;
    if (json is Map && json['tags'] != null && list is! List) {
      out.add('"tags" is not a list.');
      return out;
    }
    if (list is! List) return out;
    final seen = <String>{};
    for (var i = 0; i < list.length; i++) {
      final name = _nameOf(list[i]);
      if (name.isEmpty) {
        out.add('tags[$i] has no name, so it is skipped.');
      } else if (!seen.add(name)) {
        out.add('"$name" is listed twice.');
      }
    }
    return out;
  }

  // A tag's name, trimmed: the text itself, or a map's `name`; empty for
  // anything else.
  static String _nameOf(Object? item) => switch (item) {
    String() => item.trim(),
    Map() => '${item['name'] ?? ''}'.trim(),
    _ => '',
  };
}
