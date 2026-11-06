/// The scene format's step from v7 to v8.
library;

import 'package:meta/meta.dart';

import '../../migration/migration_hooks.dart';
import '../../migration/migration_note.dart';
import '../../migration/migration_run.dart';
import 'scene_migration.dart';

/// v7 → v8: physics bodies.
///
/// * One switch for how a body moves: `isStatic: true` becomes
///   `bodyType: 'static'`, and `isStatic` goes.
/// * Collision layers: `categoryBits` becomes `layer` (its lowest bit), and
///   `maskBits` becomes `collidesWith` — left out when it was every layer,
///   so the body follows the project's grid.
/// * Linear damping (`drag`) now defaults to 0; a body saved without it
///   keeps the old default, 0.98.
/// * A collider now follows its entity's scale. The shape of a scaled
///   entity is divided by the scale, so the collider stays the size it was;
///   a [MigrationNote] names each one.
///
/// A package's own rewrites go in [MigrationHooks.perType] or
/// [MigrationHooks.perEntity].
@internal
class V7ToV8 extends SceneMigration {
  /// The v7 → v8 step: see the class comment.
  const V7ToV8();

  @override
  int get from => 7;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final perType = run.hooks.perType(from);
    void note(String message) => run.notes.add(MigrationNote(from, message));
    final list = json['entities'];
    if (list is! List) return json;
    for (final entity in list.whereType<Map<String, dynamic>>()) {
      final components = entity['components'];
      if (components is List) {
        final where = '${entity['name'] ?? '(unnamed)'}';
        Map? transform;
        for (final c in components) {
          if (c is Map && c['type'] == 'TransformComponent') {
            transform = c['fields'] as Map?;
          }
        }
        for (final c in components) {
          if (c is! Map) continue;
          final fields = c['fields'];
          if (fields is! Map<String, dynamic>) continue;
          final type = c['type'];
          if (type == 'PhysicsBodyComponent') {
            body(fields, transform?['scale'], where: where, note: note);
          }
          perType[type]?.call(fields);
        }
      }
      for (final migrate in run.hooks.perEntity(from)) {
        migrate(entity, json);
      }
    }
    return json;
  }

  /// A body component's [fields] brought to v8, its entity's transform
  /// [scale] as saved. [note] hears about a collider that was resized.
  static void body(
    Map<String, dynamic> fields,
    Object? scale, {
    String where = '',
    void Function(String message)? note,
  }) {
    if (fields.remove('isStatic') == true) fields['bodyType'] = 'static';
    if (fields.containsKey('categoryBits')) {
      final bits = _bits(fields.remove('categoryBits') as num?) ?? 1;
      var layer = 0;
      while (layer < 16 && (bits >> layer) & 1 == 0) {
        layer++;
      }
      if (layer == 16) layer = 0;
      if (bits & 0xFFFF != 1 << layer) {
        note?.call(
          '$where: its collision category was $bits, which is not one '
          'layer; it is now on layer $layer.',
        );
      }
      if (layer != 0) fields['layer'] = layer;
    }
    if (fields.containsKey('maskBits')) {
      final mask =
          (_bits(fields.remove('maskBits') as num?) ?? 0xFFFF) & 0xFFFF;
      if (mask != 0xFFFF) fields['collidesWith'] = mask;
    }
    fields.putIfAbsent('drag', () => 0.98);

    if (scale is! Map) return;
    final sx = (scale['x'] as num?)?.toDouble() ?? 1.0;
    final sy = (scale['y'] as num?)?.toDouble() ?? 1.0;
    if (sx == 1 && sy == 1) return;
    final shape = fields['shape'];
    if (shape is! Map || sx.abs() < 1e-9 || sy.abs() < 1e-9) return;
    unscaleShape(shape, sx, sy);
    note?.call(
      '$where: a collider now grows with its entity\'s scale '
      '(${_fmt(sx)} × ${_fmt(sy)}); its shape was divided by it to stay the '
      'size it was.',
    );
  }

  /// [shape], as saved, divided by ([sx], [sy]) — what, scaled again by the
  /// physics system, is the shape it was. Neither may be zero.
  static void unscaleShape(Map shape, double sx, double sy) {
    final ax = sx.abs(), ay = sy.abs();
    double d(Object? v, double fallback) => v is num ? v.toDouble() : fallback;
    Map<String, double> point(Object? p) {
      final m = p is Map ? p : const {};
      return {'dx': d(m['dx'], 0) / sx, 'dy': d(m['dy'], 0) / sy};
    }

    List points(Object? v) {
      final out = [
        if (v is List)
          for (final p in v) point(p),
      ];
      return sx * sy < 0 ? out.reversed.toList() : out;
    }

    switch (shape['kind']) {
      case 'circle':
        shape['radius'] = d(shape['radius'], 16) / (ax > ay ? ax : ay);
        if (shape['center'] != null) shape['center'] = point(shape['center']);
      case 'rectangle':
        shape['width'] = d(shape['width'], 64) / ax;
        shape['height'] = d(shape['height'], 64) / ay;
      case 'polygon':
        shape['vertices'] = points(shape['vertices']);
      case 'rounded_polygon':
        shape['vertices'] = points(shape['vertices']);
        shape['cornerRadius'] =
            d(shape['cornerRadius'], 6) / (ax < ay ? ax : ay);
      case 'capsule':
        final c1 = point(shape['center1']), c2 = point(shape['center2']);
        final across = c1['dx'] == c2['dx']
            ? ax
            : c1['dy'] == c2['dy']
            ? ay
            : (ax > ay ? ax : ay);
        shape
          ..['center1'] = c1
          ..['center2'] = c2
          ..['radius'] = d(shape['radius'], 8) / across;
      case 'segment':
        shape
          ..['point1'] = point(shape['point1'])
          ..['point2'] = point(shape['point2'])
          ..['thickness'] = d(shape['thickness'], 2) / (ax > ay ? ax : ay);
      case 'chain':
        shape
          ..['vertices'] = points(shape['vertices'])
          ..['thickness'] = d(shape['thickness'], 2) / (ax > ay ? ax : ay);
    }
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  // A bit mask as saved; null for none, or for a number no mask can be
  // (JSON reads 1e400 as infinity).
  static int? _bits(num? v) => v != null && v.isFinite ? v.toInt() : null;
}
