/// Renamed components and fields, ready to apply: the engine's own of scene
/// format 11 and the packages' ([MigrationHooks.renamedTypes],
/// [MigrationHooks.renamedFields]), each chain followed to its newest name.
library;

import 'package:meta/meta.dart';

import 'migration_hooks.dart';

/// Old component and field names → the names now, for one migration: what
/// to rename in a component, a prefab instance's block and a timeline's
/// tracks.
@internal
final class ComponentRenames {
  ComponentRenames._(this.types, this.fields);

  /// What every load renames, whatever a file's version: [hooks]' own.
  /// Throws a [StateError] when they loop.
  factory ComponentRenames.of(MigrationHooks hooks) =>
      ComponentRenames._from(hooks.renamedTypes, hooks.renamedFields);

  /// What scene format 11 (and timeline format 3) renames: the engine's
  /// own, with [hooks]' on top. Throws a [StateError] when they loop.
  factory ComponentRenames.formatEleven(MigrationHooks hooks) =>
      ComponentRenames._from(
        {...engineTypes, ...hooks.renamedTypes},
        {
          ...engineFields,
          for (final MapEntry(:key, :value) in hooks.renamedFields.entries)
            key: {...?engineFields[key], ...value},
        },
      );

  factory ComponentRenames._from(
    Map<String, String> types,
    Map<String, Map<String, String>> fields,
  ) {
    final resolved = _resolve(types, 'component types');
    // A package's field renames are filed by the type's name now; one
    // filed by an older name counts for the newest.
    final byType = <String, Map<String, String>>{};
    for (final MapEntry(:key, :value) in fields.entries) {
      (byType[resolved[key] ?? key] ??= {}).addAll(value);
    }
    return ComponentRenames._(resolved, {
      for (final MapEntry(:key, :value) in byType.entries)
        if (_resolve(value, 'fields of $key') case final table
            when table.isNotEmpty)
          key: table,
    });
  }

  /// The engine's renamed component types: v10 name → v11 name. Every
  /// component's name came to end in `Component`, and one with separate
  /// 2-D and 3-D versions says which.
  static const Map<String, String> engineTypes = {
    'RigidBody2D': 'RigidBody2DComponent',
    'Collider2D': 'Collider2DComponent',
    'CharacterBody2D': 'CharacterBody2DComponent',
    'DistanceJoint2D': 'DistanceJoint2DComponent',
    'FixedJoint2D': 'FixedJoint2DComponent',
    'SliderJoint2D': 'SliderJoint2DComponent',
    'WheelJoint2D': 'WheelJoint2DComponent',
    'RigidBody3D': 'RigidBody3DComponent',
    'Collider3D': 'Collider3DComponent',
    'CharacterBody3D': 'CharacterBody3DComponent',
    'DistanceJoint3D': 'DistanceJoint3DComponent',
    'FixedJoint3D': 'FixedJoint3DComponent',
    'HingeJoint3D': 'HingeJoint3DComponent',
    'PointJoint3D': 'PointJoint3DComponent',
    'SixDofJoint3D': 'SixDofJoint3DComponent',
    'SliderJoint3D': 'SliderJoint3DComponent',
    'CameraCollision3D': 'CameraCollision3DComponent',
    'Light2D': 'Light2DComponent',
    'LightComponent': 'Light3DComponent',
    'Lighting2D': 'Lighting2DComponent',
    'ShadowCaster2D': 'ShadowCaster2DComponent',
    'Material2D': 'Material2DComponent',
    'ScreenMaterial': 'ScreenMaterialComponent',
    'MaterialOverrides3D': 'MaterialOverrides3DComponent',
    'CapsuleComponent': 'Capsule2DComponent',
    'CircleComponent': 'Circle2DComponent',
    'LineComponent': 'Line2DComponent',
    'PolygonComponent': 'Polygon2DComponent',
    'RectangleComponent': 'Rectangle2DComponent',
    'Arch3D': 'Arch3DComponent',
    'Capsule3D': 'Capsule3DComponent',
    'Cone3D': 'Cone3DComponent',
    'Cube3D': 'Cube3DComponent',
    'Cylinder3D': 'Cylinder3DComponent',
    'Plane3D': 'Plane3DComponent',
    'Polygon3D': 'Polygon3DComponent',
    'Ramp3D': 'Ramp3DComponent',
    'Sphere3D': 'Sphere3DComponent',
    'Stairs3D': 'Stairs3DComponent',
    'Torus3D': 'Torus3DComponent',
  };

  /// The engine's renamed fields, by component (its v11 name): v10 field
  /// name → v11. One a 2-D/3-D twin also has takes the twin's name, `3D`
  /// is spelled as everywhere else, and a timeline trigger's actions are
  /// named as actions.
  static const Map<String, Map<String, String>> engineFields = {
    'Light2DComponent': {'colour': 'color', 'castsShadows': 'castShadows'},
    'AudioSourceComponent': {'is3d': 'is3D'},
    'TimelineTriggerComponent': {
      'onEnter': 'enterAction',
      'onExit': 'exitAction',
    },
  };

  /// Component types: old name → the name now.
  final Map<String, String> types;

  /// Fields, by component type (its name now): old name → the name now.
  final Map<String, Map<String, String>> fields;

  /// Whether it renames nothing.
  bool get isEmpty => types.isEmpty && fields.isEmpty;

  /// The name a component saved as [type] has now: [type] itself when it
  /// was not renamed.
  Object? typeOf(Object? type) => types[type] ?? type;

  /// Renames [component]'s `type`, then the keys of its `fields` — in
  /// place when [write] — and says whether anything is renamed. Without
  /// [write] it only looks.
  bool renameComponent(Map component, {required bool write}) {
    final to = types[component['type']];
    if (to != null && write) component['type'] = to;
    final fields = component['fields'];
    final renamedFields =
        fields is Map &&
        renameFields(to ?? component['type'], fields, write: write);
    return to != null || renamedFields;
  }

  /// Renames the keys of [fields], a component's of [type] (its name now),
  /// in place when [write]; says whether any is renamed. See [renameKeys].
  bool renameFields(Object? type, Map fields, {required bool write}) {
    final table = this.fields[type];
    if (table == null || !fields.keys.any(table.containsKey)) return false;
    if (write) renameKeys(fields, table);
    return true;
  }

  /// Renames what a prefab instance's [block] names — in place when
  /// [write] — and says whether anything is renamed: the component and the
  /// field each of its `overrides` changes, the components it adds
  /// (`addedComponents`: their types and fields) and the types it takes off
  /// (`removedComponents`).
  bool renameInPrefab(Map block, {required bool write}) {
    var changed = false;
    for (final o in _maps(block['overrides'])) {
      final to = types[o['component']];
      if (to != null) {
        changed = true;
        if (write) o['component'] = to;
      }
      final field = fields[to ?? o['component']]?[o['field']];
      if (field != null) {
        changed = true;
        if (write) o['field'] = field;
      }
    }
    for (final a in _maps(block['addedComponents'])) {
      final component = a['component'];
      if (component is Map && renameComponent(component, write: write)) {
        changed = true;
      }
    }
    for (final r in _maps(block['removedComponents'])) {
      final list = r['types'];
      if (list is! List) continue;
      for (var i = 0; i < list.length; i++) {
        final to = types[list[i]];
        if (to == null) continue;
        changed = true;
        if (write) list[i] = to;
      }
    }
    return changed;
  }

  /// Renames the component and the field each track of [timeline] keys —
  /// in place when [write] — and says whether any is renamed.
  bool renameTracks(Map timeline, {required bool write}) {
    var changed = false;
    for (final track in _maps(timeline['tracks'])) {
      final to = types[track['component']];
      if (to != null) {
        changed = true;
        if (write) track['component'] = to;
      }
      final field = fields[to ?? track['component']]?[track['field']];
      if (field != null) {
        changed = true;
        if (write) track['field'] = field;
      }
    }
    return changed;
  }

  /// Renames, in place, the keys of [map] that [renames] lists, each where
  /// the old key was, so a migrated file reads in the order it was written.
  /// An old key whose new name [map] already has is dropped: the new one is
  /// kept, where it is.
  static void renameKeys(Map map, Map<String, String> renames) {
    final had = map.keys.toSet();
    final entries = map.entries.toList();
    map.clear();
    for (final MapEntry(:key, :value) in entries) {
      final to = renames[key] ?? key;
      // The new name is there already: the old one goes.
      if (to != key && had.contains(to)) continue;
      // Two old names of one new name: the first is kept.
      if (!map.containsKey(to)) map[to] = value;
    }
  }

  static Iterable<Map> _maps(Object? list) =>
      list is List ? list.whereType<Map>() : const [];

  /// [renames] with each chain followed to its newest name (`A → B`,
  /// `B → C`: `A → C`, `B → C`), and names renamed to themselves left out.
  /// Throws a [StateError] for names that loop; [what] names them.
  static Map<String, String> _resolve(
    Map<String, String> renames,
    String what,
  ) {
    final out = <String, String>{};
    for (final from in renames.keys) {
      final path = [from];
      var to = renames[from]!;
      while (true) {
        final next = renames[to];
        if (next == null || next == to) break;
        path.add(to);
        if (path.indexOf(to) != path.length - 1) {
          throw StateError(
            'The renamed $what loop: ${path.join(' → ')}. A rename must '
            'end at a name that is not renamed again.',
          );
        }
        to = next;
      }
      if (to != from) out[from] = to;
    }
    return out;
  }
}
