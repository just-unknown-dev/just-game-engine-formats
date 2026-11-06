/// The scene format's step from v8 to v9.
library;

import 'dart:math' as math;

import 'package:meta/meta.dart';

import '../../migration/migration_hooks.dart';
import '../../migration/migration_run.dart';
import 'scene_migration.dart';

/// v8 → v9: one physics model for 2-D and 3-D.
///
/// * A `PhysicsBodyComponent` becomes a `RigidBody2D` — how it moves — and a
///   `Collider2D` — its shape — beside it, as a 3-D body is a `RigidBody3D`
///   and a `Collider3D`. Names follow the 3-D ones: `drag` is
///   `linearDamping`, `fixedRotation` `lockRotation`, `isBullet`
///   `continuousCollision`, `isOneWay` (on the collider) `oneWay`. Every
///   setting is written out, so a body keeps the old defaults it was saved
///   with.
/// * The shape becomes the collider's own fields: a rectangle a `box` of
///   `size`, a circle's centre and a capsule's middle part of its `offset`,
///   a capsule upright with a `rotation`, a polygon's or a chain's vertices
///   its `points`.
/// * The joints are `DistanceJoint2D`, `FixedJoint2D` (was weld),
///   `SliderJoint2D` (was prismatic) and `WheelJoint2D`, naming the other
///   body as a target (`connectedBody`) rather than by name alone.
///
/// A package's own rewrites go in [MigrationHooks.perType] or
/// [MigrationHooks.perEntity].
@internal
class V8ToV9 extends SceneMigration {
  /// The v8 → v9 step: see the class comment.
  const V8ToV9();

  @override
  int get from => 8;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final perType = run.hooks.perType(from);
    final list = json['entities'];
    if (list is! List) return json;
    for (final entity in list.whereType<Map<String, dynamic>>()) {
      final components = entity['components'];
      if (components is List) {
        final out = <Object?>[];
        for (final c in components) {
          if (c is! Map) {
            out.add(c);
            continue;
          }
          final fields = c['fields'];
          final type = c['type'];
          if (fields is! Map<String, dynamic>) {
            out.add(c);
            continue;
          }
          if (type == 'PhysicsBodyComponent') {
            out
              ..add({'type': 'RigidBody2D', 'fields': rigidBody(fields)})
              ..add({'type': 'Collider2D', 'fields': collider(fields)});
            continue;
          }
          final joint = _joints[type];
          if (joint != null) {
            c['type'] = joint;
            c['fields'] = this.joint(fields);
          }
          out.add(c);
        }
        for (final c in out) {
          if (c is Map && c['fields'] is Map<String, dynamic>) {
            perType[c['type']]?.call(c['fields'] as Map<String, dynamic>);
          }
        }
        entity['components'] = out;
      }
      for (final migrate in run.hooks.perEntity(from)) {
        migrate(entity, json);
      }
    }
    return json;
  }

  static const Map<String, String> _joints = {
    'DistanceJointComponent': 'DistanceJoint2D',
    'WeldJointComponent': 'FixedJoint2D',
    'PrismaticJointComponent': 'SliderJoint2D',
    'WheelJointComponent': 'WheelJoint2D',
  };

  /// A v8 body's [fields] as a `RigidBody2D`'s, every one written out with
  /// the old default where it was left out.
  static Map<String, dynamic> rigidBody(Map<String, dynamic> fields) {
    Object? v(String key, Object? fallback) =>
        fields.containsKey(key) ? fields[key] : fallback;
    return {
      'bodyType': v('bodyType', 'dynamic'),
      'mass': v('mass', 1.0),
      'layer': v('layer', 0),
      'collidesWith': v('collidesWith', null),
      'isSensor': v('isSensor', false),
      'friction': v('friction', 0.2),
      'restitution': v('restitution', 0.8),
      'gravityScale': v('gravityScale', 1.0),
      'linearDamping': v('drag', 0.0),
      'angularDamping': v('angularDamping', 0.0),
      'continuousCollision': v('isBullet', false),
      'canSleep': v('canSleep', true),
      'lockRotation': v('fixedRotation', false),
      'initialVelocity': v('initialVelocity', const {'dx': 0.0, 'dy': 0.0}),
      'initialAngularVelocity': v('initialAngularVelocity', 0.0),
      'groupIndex': v('groupIndex', 0),
    };
  }

  /// A v8 body's [fields] as a `Collider2D`'s: its shape spread over the
  /// collider's own fields, its offset, its one-way settings.
  static Map<String, dynamic> collider(Map<String, dynamic> fields) {
    double d(Object? v, double fallback) => v is num ? v.toDouble() : fallback;
    (double, double) pt(Object? p) {
      final m = p is Map ? p : const {};
      return (d(m['dx'], 0), d(m['dy'], 0));
    }

    Map<String, double> offsetOf((double, double) p) => {
      'dx': p.$1,
      'dy': p.$2,
    };
    List<Map<String, double>> pointsOf(Object? list) => [
      if (list is List)
        for (final p in list) offsetOf(pt(p)),
    ];

    final offset = pt(fields['offset']);
    var ox = offset.$1, oy = offset.$2;
    final out = <String, dynamic>{};
    final shape = fields['shape'];
    final s = shape is Map
        ? shape
        : const {'kind': 'rectangle', 'width': 64.0, 'height': 64.0};
    switch (s['kind']) {
      case 'circle':
        final c = pt(s['center']);
        ox += c.$1;
        oy += c.$2;
        out
          ..['shape'] = 'circle'
          ..['radius'] = d(s['radius'], 16);
      case 'polygon':
        out
          ..['shape'] = 'polygon'
          ..['points'] = pointsOf(s['vertices']);
      case 'rounded_polygon':
        final points = pointsOf(s['vertices']);
        final r = d(s['cornerRadius'], 6);
        final box = _boxOf(points);
        if (box != null) {
          ox += box.$1;
          oy += box.$2;
          out
            ..['shape'] = 'box'
            ..['size'] = {'x': box.$3 + 2 * r, 'y': box.$4 + 2 * r}
            ..['cornerRadius'] = r;
        } else {
          out
            ..['shape'] = 'polygon'
            ..['points'] = points
            ..['cornerRadius'] = r;
        }
      case 'capsule':
        final a = pt(s['center1']), b = pt(s['center2']);
        final r = d(s['radius'], 8);
        final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
        final length = math.sqrt(dx * dx + dy * dy);
        ox += (a.$1 + b.$1) / 2;
        oy += (a.$2 + b.$2) / 2;
        out
          ..['shape'] = 'capsule'
          ..['radius'] = r
          ..['height'] = length + 2 * r
          // Upright runs along +Y; turned by θ it runs along (−sin θ, cos θ).
          ..['rotation'] = length < 1e-9 ? 0.0 : math.atan2(-dx, dy);
      case 'segment':
        out
          ..['shape'] = 'segment'
          ..['points'] = [offsetOf(pt(s['point1'])), offsetOf(pt(s['point2']))]
          ..['thickness'] = d(s['thickness'], 2);
      case 'chain':
        out
          ..['shape'] = 'chain'
          ..['points'] = pointsOf(s['vertices'])
          ..['loop'] = s['loop'] == true
          ..['thickness'] = d(s['thickness'], 2);
      default: // 'rectangle', and anything unknown as the old fallback did
        out
          ..['shape'] = 'box'
          ..['size'] = {'x': d(s['width'], 64), 'y': d(s['height'], 64)};
    }
    return out
      ..['offset'] = {'dx': ox, 'dy': oy}
      ..['oneWay'] = fields['isOneWay'] == true
      ..['oneWayDirection'] = fields['oneWayDirection'] ?? 'fromAbove'
      ..['showDebugOutline'] = fields['showDebugOutline'] ?? true;
  }

  /// The middle and size (x, y, width, height) of [points] when they are
  /// the four corners of an upright rectangle, else null.
  static (double, double, double, double)? _boxOf(
    List<Map<String, double>> points,
  ) {
    if (points.length != 4) return null;
    final xs = {for (final p in points) p['dx']!},
        ys = {for (final p in points) p['dy']!};
    if (xs.length != 2 || ys.length != 2) return null;
    final x0 = xs.reduce(math.min), x1 = xs.reduce(math.max);
    final y0 = ys.reduce(math.min), y1 = ys.reduce(math.max);
    return ((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0);
  }

  /// A v8 joint's [fields] under their v9 names, its target a target.
  Map<String, dynamic> joint(Map<String, dynamic> fields) {
    final out = <String, dynamic>{};
    const renames = {
      'localAnchorA': 'anchor',
      'localAnchorB': 'connectedAnchor',
      'enableLimit': 'useLimits',
      'lowerTranslation': 'minPosition',
      'upperTranslation': 'maxPosition',
      'maxMotorForce': 'motorMaxForce',
      'suspensionAxis': 'axis',
      'maxMotorTorque': 'motorMaxTorque',
    };
    fields.forEach((key, value) {
      if (key == 'targetEntityName') {
        final name = value is String ? value.trim() : '';
        out['connectedBody'] = name.isEmpty ? null : {'name': name};
      } else {
        out[renames[key] ?? key] = value;
      }
    });
    out.putIfAbsent('enabled', () => true);
    return out;
  }
}
