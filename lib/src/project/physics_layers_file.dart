/// The project's physics layers file: `assets/project/physics.json`.
library;

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

/// One layer in `assets/project/physics.json`.
final class PhysicsLayerEntry {
  /// Layer [index] (0–15), called [name], colliding with all but [ignores].
  const PhysicsLayerEntry(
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

  /// The entry as the file holds it: `index`, and the rest only when set.
  Map<String, dynamic> toJson() => {
    'index': index,
    if (name.isNotEmpty) 'name': name,
    'color': ?color,
    if (description.isNotEmpty) 'description': description,
    if (ignores.isNotEmpty) 'ignores': [...ignores],
  };
}

/// `assets/project/physics.json`: the named physics layers and which of
/// them collide —
/// `{version, layers: [{index, name?, color?, description?, ignores?}]}`.
///
/// The one reader and writer of the file: the engine's `PhysicsLayers`,
/// the editor and `just game check` all read it through [read], so they
/// agree on every file.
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
  static int versionOf(Map json) => readFormatVersion(
    json,
    'version',
    kind: 'physics layers file',
    missing: formatVersion,
  );

  /// The layers [json], decoded JSON, describes, in the file's order;
  /// entries with no index, or one out of range, are skipped, and so are
  /// `ignores` out of range. A layer listed twice is read twice: applied in
  /// order, the later name wins and the ignores add up.
  ///
  /// Throws [FormatException] when it is not an object or is broken — a
  /// `version` that is not a whole number, an `index` that is not a number
  /// — and [UnsupportedFormatVersionException] for a newer one.
  static List<PhysicsLayerEntry> read(Object? json) {
    if (json is! Map) {
      throw const FormatException('The physics layers file is not an object.');
    }
    final version = versionOf(json);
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
            PhysicsLayerEntry(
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

  /// [layers] as the file holds them: `{version, layers}`, each layer as
  /// [PhysicsLayerEntry.toJson] writes it. Which layers to list — those
  /// with anything set — is the caller's choice.
  static Map<String, dynamic> toJson(Iterable<PhysicsLayerEntry> layers) => {
    'version': formatVersion,
    'layers': [for (final l in layers) l.toJson()],
  };

  // [v] as a layer number, or null when it is none, not whole-able
  // (infinite) or out of range.
  static int? _layer(num? v) {
    final i = finiteInt(v);
    return i != null && i >= 0 && i < count ? i : null;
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
