/// Prefab files: `*.prefab.json`.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import '../scene/scene_format.dart';
import 'prefab_instance.dart';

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
/// up to date as a scene is ([migrated]).
final class PrefabFile {
  /// A prefab called [name] of [entities] — parents before their children,
  /// one at the top — whose components are in scene format [sceneFormat].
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

  /// Reads a saved prefab.
  ///
  /// Throws an [UnsupportedFormatVersionException] for one newer than this
  /// reads — its own format, or the scene format its components are in
  /// (`sceneFormat` above `SceneFormat.current`), which no migration could
  /// bring back — and a [FormatException] for one that is broken (a version
  /// that is not a whole number, a value of the wrong type) or whose
  /// entities do not hang together ([validate]).
  factory PrefabFile.fromJson(Map json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException('prefab', version, formatVersion);
    }
    final sceneFormat = readFormatVersion(
      json,
      'sceneFormat',
      kind: 'prefab',
      missing: SceneFormat.current,
    );
    if (sceneFormat > SceneFormat.current) {
      throw UnsupportedFormatVersionException(
        'prefab',
        sceneFormat,
        SceneFormat.current,
      );
    }
    final file = readingJson('Prefab', () {
      final list = json['entities'];
      if (list is! List) {
        throw const FormatException('A prefab lists its "entities".');
      }
      return PrefabFile(
        name: json['name'] as String? ?? 'Prefab',
        sceneFormat: sceneFormat,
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

  /// Reads [source], a prefab file's text, as [PrefabFile.fromJson] does.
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

  /// The prefab as its file holds it.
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
  /// prefabs change, brought up to date by [migrate] — the scene migration,
  /// run over its entities as over a scene's at [sceneFormat]:
  /// `(scene) => SceneFormat.migrate(scene, hooks: context.migrations)`.
  ///
  /// Run whatever the version, so a current prefab takes a package's
  /// renamed components and fields too. Itself when [migrate] changes
  /// nothing (returns its input), as for a current prefab naming none of
  /// them.
  PrefabFile migrated(
    Map<String, dynamic> Function(Map<String, dynamic> scene) migrate,
  ) {
    final scene = <String, dynamic>{
      'version': sceneFormat,
      'entities': [
        for (final e in entities)
          {
            'name': e.name,
            'components': e.components,
            if (e.prefab != null) 'prefab': e.prefab!.toJson(),
          },
      ],
    };
    final moved = migrate(scene);
    if (identical(moved, scene)) return this;
    final list = moved['entities'] as List;
    return PrefabFile(
      name: name,
      entities: [
        for (var i = 0; i < entities.length; i++)
          entities[i]._migratedTo(list[i] as Map),
      ],
    );
  }
}

/// One entity of a [PrefabFile].
final class PrefabEntity {
  /// The entity [id], called [name], under [parent] (none at the top),
  /// switched on unless [enabled] says; with its own [components], or an
  /// instance of another prefab ([prefab]).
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

  /// Reads [toJson]'s shape.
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

  /// The entity as its prefab file holds it: its `prefab` block in place of
  /// `components` when it is an instance.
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

  /// A copy with [components] in place of its own.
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
