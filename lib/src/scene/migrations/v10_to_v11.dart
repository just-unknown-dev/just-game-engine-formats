/// The scene format's step from v10 to v11.
library;

import 'package:meta/meta.dart';

import '../../material/material_2d_file.dart';
import '../../migration/component_renames.dart';
import '../../migration/migration_hooks.dart';
import '../../migration/migration_run.dart';
import 'scene_migration.dart';

/// v10 → v11: every component's name ends in `Component`, and one with
/// separate 2-D and 3-D versions says which (`RigidBody2D` is
/// `RigidBody2DComponent`, the 3-D `LightComponent` is `Light3DComponent`,
/// the 2-D `CircleComponent` is `Circle2DComponent`);
/// [ComponentRenames.engineTypes] lists them. Some fields are renamed too
/// ([ComponentRenames.engineFields]): one a 2-D/3-D twin also has takes the
/// twin's name (a 2-D light's `colour` is `color`, its `castsShadows`
/// `castShadows`), `3D` is spelled as everywhere else (a sound's `is3d` is
/// `is3D`), and a timeline trigger's `onEnter` and `onExit`, which are not
/// callbacks, are `enterAction` and `exitAction`. A renamed field keeps its
/// place among the others. A 2-D material's colour values are keyed
/// `color` ([renameMaterial2DKeys]).
///
/// Renames each component's `type` and fields, and what a prefab instance
/// names: the component and field of each field it changes (`overrides`),
/// the components it adds (`addedComponents`) and removes
/// (`removedComponents`). A package's own renames
/// ([MigrationHooks.renamedTypes], [MigrationHooks.renamedFields]) are
/// applied here too, so its [MigrationHooks.perEntity] rules for v10 see
/// the new names; its [MigrationHooks.perType] rules for v10 run first, by
/// the v10 name. (Every load applies a package's renames again, whatever
/// the version: `SceneFormat.migrate`.)
@internal
class V10ToV11 extends SceneMigration {
  /// The v10 → v11 step: see the class comment.
  const V10ToV11();

  @override
  int get from => 10;

  /// The components whose `overrides` key a 2-D material's values.
  static const Set<String> _material2DOverrides = {
    'Material2DComponent',
    'ScreenMaterialComponent',
  };

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final renames = ComponentRenames.formatEleven(run.hooks);
    final perType = run.hooks.perType(from);
    final list = json['entities'];
    if (list is! List) return json;
    for (final entity in list.whereType<Map<String, dynamic>>()) {
      final components = entity['components'];
      if (components is List) {
        for (final c in components.whereType<Map>()) {
          if (c['fields'] is Map<String, dynamic>) {
            perType[c['type']]?.call(c['fields'] as Map<String, dynamic>);
          }
          renames.renameComponent(c, write: true);
          _material2DValues(c['type'], c['fields']);
        }
      }
      final prefab = entity['prefab'];
      if (prefab is Map) {
        renames.renameInPrefab(prefab, write: true);
        _material2DValuesInPrefab(prefab);
      }
      for (final migrate in run.hooks.perEntity(from)) {
        migrate(entity, json);
      }
    }
    return json;
  }

  /// The 2-D material values a component of [type] (its v11 name) keys in
  /// its `overrides`, renamed in place.
  static void _material2DValues(Object? type, Object? fields) {
    if (!_material2DOverrides.contains(type) || fields is! Map) return;
    final overrides = fields['overrides'];
    if (overrides is Map) renameMaterial2DKeys(overrides);
  }

  /// The same for what a prefab instance's [block] changes and adds.
  static void _material2DValuesInPrefab(Map block) {
    final overrides = block['overrides'];
    for (final o
        in overrides is List ? overrides.whereType<Map>() : const <Map>[]) {
      final value = o['value'];
      if (o['field'] == 'overrides' &&
          _material2DOverrides.contains(o['component']) &&
          value is Map) {
        renameMaterial2DKeys(value);
      }
    }
    final added = block['addedComponents'];
    for (final a in added is List ? added.whereType<Map>() : const <Map>[]) {
      final component = a['component'];
      if (component is Map) {
        _material2DValues(component['type'], component['fields']);
      }
    }
  }

  /// Renames, in place and in order, the keys of [values] — a 2-D
  /// material's values by key (`effect.name`) — that 2-D material file
  /// format 1 named otherwise ([Material2DFile.format1Names]):
  /// `tint.colour` is `tint.color`.
  static void renameMaterial2DKeys(Map values) {
    Object? renamed(Object? key) {
      if (key is! String) return key;
      final dot = key.indexOf('.');
      final to = Material2DFile.format1Names[key.substring(dot + 1)];
      return to == null ? key : '${key.substring(0, dot + 1)}$to';
    }

    if (values.keys.every((k) => renamed(k) == k)) return;
    final entries = values.entries.toList();
    values.clear();
    for (final e in entries) {
      values[renamed(e.key)] = e.value;
    }
  }
}
