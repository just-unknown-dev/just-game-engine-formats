/// The scene format's step from v5 to v6.
library;

import 'package:meta/meta.dart';

import '../../migration/migration_hooks.dart';
import '../../migration/migration_note.dart';
import '../../migration/migration_run.dart';
import '../../timeline/timeline_format.dart';
import 'scene_migration.dart';

/// v5 → v6: every entity is 3-D.
///
/// * A transform's `position` gains `z` (0), and its rotation — one angle
///   `rotation` plus the hidden tilts `rotationX` / `rotationY` — becomes
///   one field, `rotation: {x, y, z}` in radians.
/// * A velocity gains `z` (0).
/// * A parent link no longer saves an offset (`localOffset`,
///   `localRotation`): it follows from the world transforms, which are what
///   the scene has always shown — the saved offsets were often stale. Where
///   an offset disagreed with the transforms, a [MigrationNote] says so.
/// * The legacy `root` node tree — a 2-D copy of the transforms — goes.
/// * The scene says how it is authored: `mode` is `'2d'` unless it said.
/// * Inline timelines move to timeline format 2 ([TimelineFormat]).
///
/// A package with its own fields to move adds [MigrationHooks.perType]
/// rules (by component type, given the fields map) or
/// [MigrationHooks.perEntity] ones.
@internal
class V5ToV6 extends SceneMigration {
  /// The v5 → v6 step: positions and velocities gain `z`, a transform's
  /// three angles become `rotation: {x, y, z}`, a parent link drops
  /// `localOffset` / `localRotation`, the scene drops `root` and gains
  /// `mode`, and inline timelines move to timeline format 2.
  const V5ToV6();

  @override
  int get from => 5;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final perType = run.hooks.perType(from);
    json.remove('root');
    json['mode'] ??= '2d';
    final list = json['entities'];
    if (list is! List) return json;
    final entities = list.whereType<Map<String, dynamic>>().toList();

    // Where each entity was, before anything is rewritten — for noticing
    // stale offsets.
    final positions = <String, (double, double)>{};
    for (final e in entities) {
      final name = e['name'];
      final t = _fieldsOf(e, 'TransformComponent');
      final p = t?['position'];
      if (name is String && p is Map) {
        positions[name] = (_d(p['x']), _d(p['y']));
      }
    }

    for (final entity in entities) {
      final components = entity['components'];
      if (components is List) {
        for (final c in components) {
          if (c is! Map) continue;
          final fields = c['fields'];
          if (fields is! Map<String, dynamic>) continue;
          switch (c['type']) {
            case 'TransformComponent':
              _transform(fields);
            case 'VelocityComponent':
              _addZ(fields, 'velocity');
            case 'ParentComponent':
              _parent(fields, entity, positions, run);
            case 'TimelinePlayerComponent':
              final inline = fields['inline'];
              if (inline is Map<String, dynamic>) {
                fields['inline'] = TimelineFormat.migrate(
                  inline,
                  hooks: run.hooks,
                );
              }
          }
          perType[c['type']]?.call(fields);
        }
      }
      for (final migrate in run.hooks.perEntity(from)) {
        migrate(entity, json);
      }
    }
    // In the order the editor writes a scene: version, name, mode, the rest.
    return <String, dynamic>{
      for (final k in const ['version', 'name', 'mode'])
        if (json.containsKey(k)) k: json[k],
      for (final e in json.entries)
        if (!const ['version', 'name', 'mode'].contains(e.key)) e.key: e.value,
    };
  }

  static void _transform(Map<String, dynamic> fields) {
    _addZ(fields, 'position');
    final rotation = fields['rotation'];
    final tiltX = fields.remove('rotationX');
    final tiltY = fields.remove('rotationY');
    if (rotation is! Map) {
      fields['rotation'] = <String, dynamic>{
        'x': _d(tiltX),
        'y': _d(tiltY),
        'z': _d(rotation),
      };
    }
  }

  static void _addZ(Map<String, dynamic> fields, String key) {
    final v = fields[key];
    if (v is Map) v['z'] ??= 0.0;
  }

  static void _parent(
    Map<String, dynamic> fields,
    Map<String, dynamic> entity,
    Map<String, (double, double)> positions,
    MigrationRun run,
  ) {
    final offset = fields.remove('localOffset');
    fields.remove('localRotation');
    final name = entity['name'];
    final parentName = entity['parentName'];
    final here = positions[name];
    final there = positions[parentName];
    if (offset is Map && here != null && there != null) {
      final dx = here.$1 - there.$1, dy = here.$2 - there.$2;
      if ((dx - _d(offset['dx'])).abs() > 1e-6 ||
          (dy - _d(offset['dy'])).abs() > 1e-6) {
        run.notes.add(
          MigrationNote(
            5,
            '$name: its saved offset from $parentName '
            '(${_d(offset['dx'])}, ${_d(offset['dy'])}) disagreed with where '
            'it is ($dx, $dy); where it is was kept.',
          ),
        );
      }
    }
  }

  static Map<String, dynamic>? _fieldsOf(
    Map<String, dynamic> entity,
    String type,
  ) {
    final components = entity['components'];
    if (components is! List) return null;
    for (final c in components) {
      if (c is Map && c['type'] == type) {
        final f = c['fields'];
        if (f is Map<String, dynamic>) return f;
      }
    }
    return null;
  }

  static double _d(Object? v) => v is num ? v.toDouble() : 0.0;
}
