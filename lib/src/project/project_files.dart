/// The project's own settings files: tags and physics layers.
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

/// `assets/project/tags.json`: the project's tags, as the engine's
/// `TagLibrary` reads it — `{version, tags: [...]}`, or the oldest form, a
/// bare list; a tag as `{name, color?, description?}` or a bare name.
abstract final class TagsFile {
  /// Where it is, from the project's root.
  static const String path = 'assets/project/tags.json';

  /// The format the engine writes.
  static const int formatVersion = 1;

  /// The version [json] declares; [formatVersion] when it declares none.
  /// Throws a [FormatException] when `version` is not a whole number from
  /// 0 up.
  static int versionOf(Map<String, dynamic> json) => readFormatVersion(
    json,
    'version',
    kind: 'tag library',
    missing: formatVersion,
  );

  /// The tags in [json]. Entries without a name are skipped, as the engine
  /// skips them. Throws [UnsupportedFormatVersionException] for a file from
  /// a newer engine, and a [FormatException] when its `version` is not a
  /// whole number.
  static List<TagEntry> parse(Object? json) {
    if (json is Map) {
      final version = readFormatVersion(
        json,
        'version',
        kind: 'tag library',
        missing: formatVersion,
      );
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
    return [
      for (final item in list)
        if (item is String && item.trim().isNotEmpty)
          TagEntry(item.trim())
        else if (item is Map && '${item['name'] ?? ''}'.trim().isNotEmpty)
          TagEntry(
            '${item['name']}'.trim(),
            color: item['color'] is int ? item['color'] as int : null,
            description: item['description'] is String
                ? item['description'] as String
                : '',
          ),
    ];
  }

  /// What is wrong with [json] as a tags file, for a person: entries the
  /// engine would skip, and names used twice.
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
      final item = list[i];
      final name = item is String
          ? item.trim()
          : item is Map
          ? '${item['name'] ?? ''}'.trim()
          : '';
      if (name.isEmpty) {
        out.add('tags[$i] has no name, so it is skipped.');
      } else if (!seen.add(name)) {
        out.add('"$name" is listed twice.');
      }
    }
    return out;
  }
}

/// One layer in `assets/project/physics.json`.
final class LayerEntry {
  /// Layer [index] (0–15), called [name], colliding with all but [ignores].
  const LayerEntry(
    this.index, {
    this.name = '',
    this.color,
    this.description = '',
    this.ignores = const [],
  });

  /// Which layer: 0 to [PhysicsLayersFile.count] − 1.
  final int index;

  /// Its name; empty for an unnamed one.
  final String name;

  /// Its colour in the editor, as 0xAARRGGBB.
  final int? color;

  /// What it is for.
  final String description;

  /// The layers it does not collide with.
  final List<int> ignores;
}

/// `assets/project/physics.json`: the named physics layers and which of
/// them collide, as the engine's `PhysicsLayers` reads it —
/// `{version, layers: [{index, name?, color?, description?, ignores?}]}`.
abstract final class PhysicsLayersFile {
  /// Where it is, from the project's root.
  static const String path = 'assets/project/physics.json';

  /// The format the engine writes.
  static const int formatVersion = 1;

  /// How many layers there are.
  static const int count = 16;

  /// The longest layer name the editor allows.
  static const int maxNameLength = 24;

  /// The version [json] declares; [formatVersion] when it declares none.
  /// Throws a [FormatException] when `version` is not a whole number from
  /// 0 up.
  static int versionOf(Map<String, dynamic> json) => readFormatVersion(
    json,
    'version',
    kind: 'physics layers file',
    missing: formatVersion,
  );

  /// The layers [json] describes; entries the engine would skip (no index,
  /// or one out of range) are skipped. Throws [FormatException] when it is
  /// not an object or is broken — a `version` that is not a whole number, an
  /// `index` that is not a number — and [UnsupportedFormatVersionException]
  /// for a newer one.
  static List<LayerEntry> parse(Object? json) {
    if (json is! Map) {
      throw const FormatException('The physics layers file is not an object.');
    }
    final version = readFormatVersion(
      json,
      'version',
      kind: 'physics layers file',
      missing: formatVersion,
    );
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        'physics layers file',
        version,
        formatVersion,
      );
    }
    final layers = json['layers'];
    if (layers is! List) return const [];
    return readingJson(
      'Physics layers',
      () => [
        for (final e in layers.whereType<Map>())
          if (_layer(e['index'] as num?) case final i?)
            LayerEntry(
              i,
              name: e['name'] is String ? e['name'] as String : '',
              color: e['color'] is int ? e['color'] as int : null,
              description: e['description'] is String
                  ? e['description'] as String
                  : '',
              ignores: [
                if (e['ignores'] case final List list)
                  for (final b in list.whereType<num>()) ?_layer(b),
              ],
            ),
      ],
    );
  }

  // [v] as a layer number, or null when it is none, not whole-able
  // (infinite) or out of range.
  static int? _layer(num? v) {
    if (v == null || !v.isFinite) return null;
    final i = v.toInt();
    return i >= 0 && i < count ? i : null;
  }

  /// What is wrong with [json] as a physics layers file, for a person.
  static List<String> problems(Object? json) {
    if (json is! Map) return ['It is not a JSON object.'];
    final layers = json['layers'];
    if (layers == null) return const [];
    if (layers is! List) return ['"layers" is not a list.'];
    final out = <String>[];
    final indexes = <int>{};
    final names = <String>{};
    for (var i = 0; i < layers.length; i++) {
      final e = layers[i];
      if (e is! Map) {
        out.add('layers[$i] is not an object.');
        continue;
      }
      final raw = e['index'];
      if (raw != null && raw is! num) {
        out.add('layers[$i] has an index that is not a number.');
        continue;
      }
      final index = _layer(raw as num?);
      if (index == null) {
        out.add(
          'layers[$i] has no index from 0 to ${count - 1}, so it is skipped.',
        );
        continue;
      }
      if (!indexes.add(index)) out.add('Layer $index is listed twice.');
      final name = e['name'];
      if (name is String && name.isNotEmpty) {
        if (name.length > maxNameLength) {
          out.add(
            'Layer $index\'s name is longer than $maxNameLength characters.',
          );
        }
        if (!names.add(name.toLowerCase())) {
          out.add('Two layers are called "$name".');
        }
      }
    }
    return out;
  }
}
