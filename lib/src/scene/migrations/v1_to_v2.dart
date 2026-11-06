/// The scene format's step from v1 to v2.
library;

import 'package:meta/meta.dart';

import '../../migration/migration_run.dart';
import 'scene_migration.dart';

/// v1 → v2: the camera becomes virtual cameras.
///
/// - An entity with `CameraComponent` becomes a `VirtualCameraComponent`
///   with the same zoom. Bounds an author set become a bounds entity and a
///   `CameraConfinerComponent` naming it.
/// - `CameraFollowComponent` used to sit on the *target*. It is removed, and
///   the scene's camera is told to follow that entity by name, framed by a
///   `CameraFramingComponent` built from the old dead zone and lookahead.
/// - A scene that had a follow target but no camera entity gets a
///   `MainCamera` — that is what the old follow system did implicitly.
///
/// The old dead zone was in world units and framing is in screen fractions,
/// so the conversion assumes a `nominalView`; it is a starting point to tune,
/// not an exact translation.
@internal
class V1ToV2 extends SceneMigration {
  /// The v1 → v2 step: each `CameraComponent` becomes a
  /// `VirtualCameraComponent` (with a `CameraFramingComponent` when
  /// something was followed, and a confiner plus a bounds entity for
  /// authored bounds); every `CameraFollowComponent` is removed; and a
  /// `MainCamera` entity is added when a follow target had no camera.
  const V1ToV2();

  @override
  int get from => 1;

  /// The view the old world-unit dead zones are read against.
  static const double nominalViewWidth = 1280;

  /// The height of that view, in world units at zoom 1; its width is
  /// [nominalViewWidth].
  static const double nominalViewHeight = 720;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final list = json['entities'];
    if (list is! List) return json;
    final entities = list.whereType<Map<String, dynamic>>().toList();

    // Who the camera followed: the enabled follow with the lowest priority.
    Map<String, dynamic>? followed;
    Map<String, dynamic>? follow;
    for (final entity in entities) {
      final f = _fieldsOf(entity, 'CameraFollowComponent');
      if (f == null || f['enabled'] == false) continue;
      final priority = (f['priority'] as num?) ?? 0;
      if (follow == null || priority < ((follow['priority'] as num?) ?? 0)) {
        followed = entity;
        follow = f;
      }
    }
    final followName = followed?['name'] as String? ?? '';

    var cameras = 0;
    for (final entity in entities) {
      final camera = _fieldsOf(entity, 'CameraComponent');
      if (camera == null) continue;
      cameras++;
      final zoom = (camera['zoom'] as num?)?.toDouble() ?? 1.0;
      final components = entity['components'] as List;
      components
        ..removeWhere((c) => c is Map && c['type'] == 'CameraComponent')
        ..add(_virtualCamera(followName, zoom));
      if (follow != null) components.add(_framing(follow, zoom));
      final bounds = _authoredBounds(camera);
      if (bounds != null) {
        final name = _uniqueName(
          list.whereType<Map<String, dynamic>>().toList(),
          '${entity['name'] ?? 'Camera'}Bounds',
        );
        list.add({
          'name': name,
          'components': [
            {
              'type': 'TransformComponent',
              'fields': {
                'position': {'x': bounds.$1, 'y': bounds.$2},
                'rotation': 0.0,
                'scale': {'x': 1.0, 'y': 1.0, 'z': 1.0},
              },
            },
            {
              'type': 'CameraBoundsComponent',
              'fields': {'width': bounds.$3, 'height': bounds.$4},
            },
          ],
        });
        components.add({
          'type': 'CameraConfinerComponent',
          'fields': {'boundsName': name, 'damping': 0.0},
        });
      }
    }

    if (cameras == 0 && followed != null && follow != null) {
      final at = _fieldsOf(followed, 'TransformComponent')?['position'];
      list.add({
        'name': _uniqueName(entities, 'MainCamera'),
        'components': [
          {
            'type': 'TransformComponent',
            'fields': {
              'position': at is Map ? Map<String, dynamic>.from(at) : _origin,
              'rotation': 0.0,
              'scale': {'x': 1.0, 'y': 1.0, 'z': 1.0},
            },
          },
          _virtualCamera(followName, 1.0),
          _framing(follow, 1.0),
        ],
      });
    }

    for (final entity in entities) {
      final components = entity['components'];
      if (components is List) {
        components.removeWhere(
          (c) => c is Map && c['type'] == 'CameraFollowComponent',
        );
      }
      for (final migrate in run.hooks.perEntity(from)) {
        migrate(entity, json);
      }
    }
    return json;
  }

  static const Map<String, dynamic> _origin = {'x': 0.0, 'y': 0.0};

  /// Centre and size of bounds somebody set, or null for the old default.
  ///
  /// `CameraComponent.bounds` was saved but never applied, so every scene
  /// carries the default 4000×800 whether or not its level fits. Turning
  /// that into a live confiner would clamp cameras that were never clamped;
  /// only bounds an author changed are carried over.
  static (double, double, double, double)? _authoredBounds(
    Map<String, dynamic> camera,
  ) {
    double? n(String key) => (camera[key] as num?)?.toDouble();
    final left = n('boundsLeft'), top = n('boundsTop');
    final width = n('boundsWidth'), height = n('boundsHeight');
    if (left == null || top == null || width == null || height == null) {
      return null;
    }
    if (width <= 0 || height <= 0) return null;
    if (left == 0 && top == 0 && width == 4000 && height == 800) return null;
    return (left + width / 2, top + height / 2, width, height);
  }

  static Map<String, dynamic>? _fieldsOf(
    Map<String, dynamic> entity,
    String type,
  ) {
    final components = entity['components'];
    if (components is! List) return null;
    for (final c in components) {
      if (c is Map && c['type'] == type && c['fields'] is Map) {
        return (c['fields'] as Map).cast<String, dynamic>();
      }
    }
    return null;
  }

  static String _uniqueName(List<Map<String, dynamic>> entities, String base) {
    final taken = {for (final e in entities) e['name']};
    if (!taken.contains(base)) return base;
    var n = 2;
    while (taken.contains('$base$n')) {
      n++;
    }
    return '$base$n';
  }

  static Map<String, dynamic> _virtualCamera(String followName, double zoom) =>
      {
        'type': 'VirtualCameraComponent',
        'fields': {
          'priority': 10,
          'enabled': true,
          'standbyUpdate': 'never',
          'followName': followName,
          'followTag': '',
          'zoom': zoom,
          'dutch': 0.0,
        },
      };

  static Map<String, dynamic> _framing(
    Map<String, dynamic> follow,
    double zoom,
  ) {
    double fraction(Object? worldUnits, double view) {
      final units = (worldUnits as num?)?.toDouble() ?? 0;
      return (units / (view / (zoom <= 0 ? 1 : zoom))).clamp(0.0, 1.0);
    }

    final lookahead = (follow['lookaheadDistance'] as num?)?.toDouble() ?? 0;
    return {
      'type': 'CameraFramingComponent',
      'fields': {
        'screenX': 0.0,
        'screenY': 0.0,
        'deadZoneWidth': fraction(follow['deadZoneWidth'], nominalViewWidth),
        'deadZoneHeight': fraction(follow['deadZoneHeight'], nominalViewHeight),
        'softZoneWidth': 0.8,
        'softZoneHeight': 0.8,
        'dampingX': 0.5,
        'dampingY': 0.5,
        // The old lookahead was a distance at full speed; a quarter second
        // of velocity is the nearest honest equivalent.
        'lookaheadTime': lookahead > 0 ? 0.25 : 0.0,
        'lookaheadSmoothing': 0.3,
        'followX': true,
        'followY': true,
      },
    };
  }
}
