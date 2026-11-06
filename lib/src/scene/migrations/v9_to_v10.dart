/// The scene format's step from v9 to v10.
library;

import 'package:meta/meta.dart';

import '../../migration/migration_hooks.dart';
import '../../migration/migration_run.dart';
import 'scene_migration.dart';

/// v9 → v10: a scene entry may be an instance of a prefab file — a
/// `prefab` block (`path`, and what it changes) in place of `components` —
/// and an entry may name an entity inside such an instance as its parent
/// (`parentTarget`, a path of the prefab's ids, beside `parentName`).
///
/// A v9 scene has neither, so nothing is rewritten; the packages' own
/// rewrites for v9 run here ([MigrationHooks.perType],
/// [MigrationHooks.perEntity]).
@internal
class V9ToV10 extends SceneMigration {
  /// The v9 → v10 step: see the class comment.
  const V9ToV10();

  @override
  int get from => 9;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final perType = run.hooks.perType(from);
    final list = json['entities'];
    if (list is! List) return json;
    for (final entity in list.whereType<Map<String, dynamic>>()) {
      final components = entity['components'];
      if (components is List) {
        for (final c in components) {
          if (c is Map && c['fields'] is Map<String, dynamic>) {
            perType[c['type']]?.call(c['fields'] as Map<String, dynamic>);
          }
        }
      }
      for (final migrate in run.hooks.perEntity(from)) {
        migrate(entity, json);
      }
    }
    return json;
  }
}
