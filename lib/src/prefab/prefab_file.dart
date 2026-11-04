import 'dart:convert';

import '../foundation/json_reading.dart';
import '../scene/scene_format.dart';

/// A prefab saved in its own file (`*.prefab.json`): entities — one at the
/// top, the rest under it — that scenes and other prefabs place as an
/// instance, changing what they need to ([PrefabInstance]).
///
/// Each entity has an [PrefabEntity.id] of its own, short and fixed for as
/// long as the prefab lives, so a scene's changes to one still find it
/// after the prefab is edited. An entity may itself be an instance of
/// another prefab ([PrefabEntity.prefab]): prefabs nest.
///
/// Components are saved as a scene saves them, in the scene format
/// [sceneFormat] was current when it was written; an older file is brought
/// up to date as a scene is.
final class PrefabFile {
  PrefabFile({
    required this.name,
    required List<PrefabEntity> entities,
    this.sceneFormat = SceneFormat.current,
  }) : entities = List.unmodifiable(entities);

  /// The version this writes, and the newest it reads.
  static const int formatVersion = 1;

  /// How files of this format end.
  static const String ending = '.prefab.json';

  /// What it is called: what an instance of it is named at first.
  final String name;

  /// Its entities, parents before their children; one at the top.
  final List<PrefabEntity> entities;

  /// The scene format its components are written in.
  final int sceneFormat;

  /// Whether [path] names a prefab file.
  static bool isPrefabPath(String path) => path.toLowerCase().endsWith(ending);

  /// The entity at the top.
  PrefabEntity get root => entities.firstWhere((e) => e.parent == null);

  /// The entity with [id], or null.
  PrefabEntity? byId(String id) {
    for (final e in entities) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// What is wrong with it, for a person; empty when nothing is. Never
  /// throws.
  List<String> validate() {
    final problems = <String>[];
    final roots = entities.where((e) => e.parent == null).length;
    if (roots != 1) {
      problems.add(
        roots == 0
            ? 'It has no entity at the top.'
            : 'It has $roots entities at the top; a prefab has one.',
      );
    }
    final seen = <String>{};
    for (final e in entities) {
      if (!PrefabEntity.isId(e.id)) {
        problems.add('"${e.id}" is not an id: letters and digits, no "/".');
      }
      if (!seen.add(e.id)) problems.add('Two entities have the id "${e.id}".');
    }
    final before = <String>{};
    for (final e in entities) {
      final parent = e.parent;
      if (parent != null && !before.contains(parent)) {
        problems.add(
          seen.contains(parent)
              ? '"${e.id}" comes before its parent "$parent".'
              : '"${e.id}" is under "$parent", which is not in it.',
        );
      }
      before.add(e.id);
    }
    return problems;
  }

  /// The format version [json] declares (1 when it declares none).
  static int versionOf(Map json) =>
      readFormatVersion(json, 'formatVersion', kind: 'prefab', missing: 1);

  /// Reads a saved prefab. Throws an [UnsupportedFormatVersionException]
  /// for one newer than this reads, a [FormatException] for one that is
  /// broken or whose entities do not hang together ([validate]).
  factory PrefabFile.fromJson(Map json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException('prefab', version, formatVersion);
    }
    final file = readingJson('Prefab', () {
      final list = json['entities'];
      if (list is! List) {
        throw const FormatException('A prefab lists its "entities".');
      }
      return PrefabFile(
        name: json['name'] as String? ?? 'Prefab',
        sceneFormat:
            (json['sceneFormat'] as num?)?.toInt() ?? SceneFormat.current,
        entities: [
          for (final e in list)
            if (e is Map)
              PrefabEntity.fromJson(e)
            else
              throw FormatException('A prefab entity is $e, not an object.'),
        ],
      );
    });
    final problems = file.validate();
    if (problems.isNotEmpty) throw FormatException('Prefab: ${problems.first}');
    return file;
  }

  /// Reads [source], a prefab file's text.
  factory PrefabFile.parse(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('This prefab is not JSON: ${e.message}');
    }
    if (json is! Map) {
      throw const FormatException('A prefab file holds a JSON object.');
    }
    return PrefabFile.fromJson(json);
  }

  Map<String, dynamic> toJson() => {
    'formatVersion': formatVersion,
    'name': name,
    'sceneFormat': sceneFormat,
    'entities': [for (final e in entities) e.toJson()],
  };

  /// The file's text: indented JSON with a newline at the end.
  String encode() =>
      '${const JsonEncoder.withIndent('  ').convert(toJson())}\n';

  /// This prefab with its components, and what its instances of other
  /// prefabs change, brought up to the current scene format by [migrate]
  /// (the scene migrations, run over its entities as a scene's); itself
  /// when it is current.
  PrefabFile migrated(
    Map<String, dynamic> Function(Map<String, dynamic> scene) migrate,
  ) {
    if (sceneFormat >= SceneFormat.current) return this;
    final scene = migrate({
      'version': sceneFormat,
      'entities': [
        for (final e in entities)
          {
            'name': e.name,
            'components': e.components,
            if (e.prefab != null) 'prefab': e.prefab!.toJson(),
          },
      ],
    });
    final moved = scene['entities'] as List;
    return PrefabFile(
      name: name,
      entities: [
        for (var i = 0; i < entities.length; i++)
          entities[i]._migratedTo(moved[i] as Map),
      ],
    );
  }
}

/// One entity of a [PrefabFile].
final class PrefabEntity {
  PrefabEntity({
    required this.id,
    required this.name,
    this.parent,
    this.enabled = true,
    List<Map<String, dynamic>> components = const [],
    this.prefab,
  }) : components = List.unmodifiable(components);

  /// Its id: fixed for as long as the prefab lives, unique in it.
  final String id;

  /// Its name, as its entity is named.
  final String name;

  /// The id of the entity it is under; null at the top.
  final String? parent;

  /// Whether it is switched on.
  final bool enabled;

  /// Its components, as a scene saves them (`{type, fields}`); none when
  /// it is an instance of another prefab — that prefab's top entity's.
  final List<Map<String, dynamic>> components;

  /// When it is an instance of another prefab: which, and what is changed.
  final PrefabInstance? prefab;

  /// Whether [text] can be an id: letters, digits, `_` and `-`.
  static bool isId(String text) => RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(text);

  factory PrefabEntity.fromJson(Map json) {
    final block = json['prefab'];
    return PrefabEntity(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      parent: json['parent'] as String?,
      enabled: json['enabled'] as bool? ?? true,
      components: [
        for (final c in json['components'] as List? ?? const [])
          jsonCopy(c as Map),
      ],
      prefab: block is Map ? PrefabInstance.fromJson(block) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (parent != null) 'parent': parent,
    if (!enabled) 'enabled': false,
    if (prefab != null)
      'prefab': prefab!.toJson()
    else
      'components': [for (final c in components) jsonCopy(c)],
  };

  PrefabEntity withComponents(List<Map<String, dynamic>> components) =>
      PrefabEntity(
        id: id,
        name: name,
        parent: parent,
        enabled: enabled,
        components: components,
        prefab: prefab,
      );

  /// This entity with the components and the instance block of [moved], its
  /// migrated JSON.
  PrefabEntity _migratedTo(Map moved) {
    final block = moved['prefab'];
    return PrefabEntity(
      id: id,
      name: name,
      parent: parent,
      enabled: enabled,
      components: [
        for (final c in moved['components'] as List? ?? const [])
          jsonCopy(c as Map),
      ],
      prefab: block is Map ? PrefabInstance.fromJson(block) : prefab,
    );
  }
}

/// One field of a component changed in an instance: on the entity at
/// [target] (a path of ids, `c3/x9` for `x9` inside the instance `c3`),
/// [component]'s [field] is [value] (as saved).
final class PrefabOverride {
  const PrefabOverride({
    required this.target,
    required this.component,
    required this.field,
    required this.value,
  });

  final String target;
  final String component;
  final String field;
  final Object? value;

  factory PrefabOverride.fromJson(Map json) => PrefabOverride(
    target: json['target'] as String,
    component: json['component'] as String,
    field: json['field'] as String,
    value: _copy(json['value']),
  );

  Map<String, dynamic> toJson() => {
    'target': target,
    'component': component,
    'field': field,
    'value': _copy(value),
  };
}

/// An instance of a prefab — in a scene, or in another prefab — and what
/// it changes: fields ([overrides]), names and switches of the entities in
/// it, entities [removed], components added and removed. Everything else
/// is the prefab's, so an edit to the prefab reaches every instance.
///
/// Entities are named by paths of ids: `b7` is the prefab's entity `b7`,
/// `c3/x9` is `x9` of the prefab nested at `c3`. The top entity is its own
/// id.
final class PrefabInstance {
  PrefabInstance({
    required this.path,
    List<PrefabOverride> overrides = const [],
    List<String> removed = const [],
    Map<String, Map<String, dynamic>> addedComponents = const {},
    Map<String, List<String>> removedComponents = const {},
    Map<String, String> names = const {},
    Map<String, bool> enabled = const {},
  }) : overrides = List.unmodifiable(overrides),
       removed = List.unmodifiable(removed),
       addedComponents = Map.unmodifiable(addedComponents),
       removedComponents = Map.unmodifiable(removedComponents),
       names = Map.unmodifiable(names),
       enabled = Map.unmodifiable(enabled);

  /// The prefab file, project-relative.
  final String path;

  /// Fields changed.
  final List<PrefabOverride> overrides;

  /// Entities left out, with everything under them.
  final List<String> removed;

  /// Components added: by `target|type`, the component as saved. Use
  /// [added] to read them by target.
  final Map<String, Map<String, dynamic>> addedComponents;

  /// Components taken off: by target, their types.
  final Map<String, List<String>> removedComponents;

  /// Entities renamed: by target.
  final Map<String, String> names;

  /// Entities switched on or off unlike the prefab: by target.
  final Map<String, bool> enabled;

  /// Whether it changes nothing.
  bool get isPlain =>
      overrides.isEmpty &&
      removed.isEmpty &&
      addedComponents.isEmpty &&
      removedComponents.isEmpty &&
      names.isEmpty &&
      enabled.isEmpty;

  /// The components added to [target].
  List<Map<String, dynamic>> added(String target) => [
    for (final e in addedComponents.entries)
      if (e.key.substring(0, e.key.lastIndexOf('|')) == target) e.value,
  ];

  /// The key [addedComponents] files a [type] added to [target] under.
  static String addedKey(String target, String type) => '$target|$type';

  factory PrefabInstance.fromJson(Map json) =>
      readingJson('Prefab instance', () {
        final path = json['path'];
        if (path is! String || path.isEmpty) {
          throw const FormatException(
            'A prefab instance names its prefab ("path").',
          );
        }
        return PrefabInstance(
          path: path,
          overrides: [
            for (final o in json['overrides'] as List? ?? const [])
              PrefabOverride.fromJson(o as Map),
          ],
          removed: [
            for (final r in json['removed'] as List? ?? const []) r as String,
          ],
          addedComponents: {
            for (final a in json['addedComponents'] as List? ?? const [])
              addedKey(
                (a as Map)['target'] as String,
                ((a['component'] as Map)['type']) as String,
              ): jsonCopy(
                a['component'] as Map,
              ),
          },
          removedComponents: {
            for (final r in json['removedComponents'] as List? ?? const [])
              (r as Map)['target'] as String: [
                for (final t in r['types'] as List) t as String,
              ],
          },
          names: {
            for (final e in (json['names'] as Map? ?? const {}).entries)
              '${e.key}': e.value as String,
          },
          enabled: {
            for (final e in (json['enabled'] as Map? ?? const {}).entries)
              '${e.key}': e.value as bool,
          },
        );
      });

  Map<String, dynamic> toJson() => {
    'path': path,
    if (overrides.isNotEmpty)
      'overrides': [for (final o in overrides) o.toJson()],
    if (removed.isNotEmpty) 'removed': [...removed],
    if (addedComponents.isNotEmpty)
      'addedComponents': [
        for (final e in addedComponents.entries)
          {
            'target': e.key.substring(0, e.key.lastIndexOf('|')),
            'component': jsonCopy(e.value),
          },
      ],
    if (removedComponents.isNotEmpty)
      'removedComponents': [
        for (final e in removedComponents.entries)
          {
            'target': e.key,
            'types': [...e.value],
          },
      ],
    if (names.isNotEmpty) 'names': {...names},
    if (enabled.isNotEmpty) 'enabled': {...enabled},
  };

  @override
  bool operator ==(Object other) =>
      other is PrefabInstance &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

Object? _copy(Object? value) => switch (value) {
  Map() => jsonCopy(value),
  List() => [for (final v in value) _copy(v)],
  _ => value,
};
