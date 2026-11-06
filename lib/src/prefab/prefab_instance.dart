/// What a prefab instance is and changes: `PrefabInstance` and
/// `PrefabOverride`.
library;

import 'dart:convert';

import 'package:meta/meta.dart';

import '../foundation/json_reading.dart';

/// One field of a component changed in an instance: on the entity at
/// [target] (a path of ids, `c3/x9` for `x9` inside the instance `c3`),
/// [component]'s [field] is [value] (as saved).
final class PrefabOverride {
  /// [component]'s [field] on the entity at [target] set to [value].
  const PrefabOverride({
    required this.target,
    required this.component,
    required this.field,
    required this.value,
  });

  /// The entity changed: a path of ids.
  final String target;

  /// The component changed, by its type.
  final String component;

  /// The field changed.
  final String field;

  /// Its value, as saved.
  final Object? value;

  /// Reads [toJson]'s shape.
  factory PrefabOverride.fromJson(Map json) => PrefabOverride(
    target: json['target'] as String,
    component: json['component'] as String,
    field: json['field'] as String,
    value: copyJsonValue(json['value']),
  );

  /// The override as an instance's block holds it.
  Map<String, dynamic> toJson() => {
    'target': target,
    'component': component,
    'field': field,
    'value': copyJsonValue(value),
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
  /// An instance of the prefab at [path], changing what the others give;
  /// a plain one, changing nothing, by default. A target given no added
  /// components is left out of [addedComponents].
  PrefabInstance({
    required this.path,
    List<PrefabOverride> overrides = const [],
    List<String> removed = const [],
    Map<String, List<Map<String, dynamic>>> addedComponents = const {},
    Map<String, List<String>> removedComponents = const {},
    Map<String, String> names = const {},
    Map<String, bool> enabled = const {},
  }) : overrides = List.unmodifiable(overrides),
       removed = List.unmodifiable(removed),
       addedComponents = Map.unmodifiable({
         for (final MapEntry(:key, :value) in addedComponents.entries)
           if (value.isNotEmpty)
             key: List<Map<String, dynamic>>.unmodifiable(value),
       }),
       removedComponents = Map.unmodifiable(removedComponents),
       names = Map.unmodifiable(names),
       enabled = Map.unmodifiable(enabled);

  /// The prefab file, project-relative.
  final String path;

  /// Fields changed.
  final List<PrefabOverride> overrides;

  /// Entities left out, with everything under them.
  final List<String> removed;

  /// Components added: by target, the components as saved
  /// (`{type, fields}`), one of each type.
  final Map<String, List<Map<String, dynamic>>> addedComponents;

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

  /// [component] put in [components]: in place of the one of its type, or
  /// at the end.
  @internal
  static void putComponent(
    List<Map<String, dynamic>> components,
    Map<String, dynamic> component,
  ) {
    final at = components.indexWhere((c) => c['type'] == component['type']);
    if (at < 0) {
      components.add(component);
    } else {
      components[at] = component;
    }
  }

  /// Reads [toJson]'s shape. A component added twice to one target is read
  /// once, the later where the first was.
  factory PrefabInstance.fromJson(Map json) =>
      readingJson('Prefab instance', () {
        final path = json['path'];
        if (path is! String || path.isEmpty) {
          throw const FormatException(
            'A prefab instance names its prefab ("path").',
          );
        }
        final added = <String, List<Map<String, dynamic>>>{};
        for (final a in json['addedComponents'] as List? ?? const []) {
          final component = jsonCopy((a as Map)['component'] as Map);
          if (component['type'] is! String) {
            throw const FormatException(
              'Prefab instance: an added component has no type.',
            );
          }
          putComponent(added[a['target'] as String] ??= [], component);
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
          addedComponents: added,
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

  /// The instance as a scene or a prefab saves it: `path`, and each change
  /// only when there is one.
  Map<String, dynamic> toJson() => {
    'path': path,
    if (overrides.isNotEmpty)
      'overrides': [for (final o in overrides) o.toJson()],
    if (removed.isNotEmpty) 'removed': [...removed],
    if (addedComponents.isNotEmpty)
      'addedComponents': [
        for (final MapEntry(key: target, value: components)
            in addedComponents.entries)
          for (final c in components)
            {'target': target, 'component': jsonCopy(c)},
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
