// v1 → v2: the camera and the follow flag on its target become a virtual
// camera that names what it follows, framed as the old dead zone was.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/foundation/json_reading.dart';
import 'package:just_game_engine_formats/src/migration/migration_run.dart';
import 'package:just_game_engine_formats/src/scene/migrations/v1_to_v2.dart';
import 'package:test/test.dart';

Map<String, dynamic> _transform(double x, double y) => {
  'type': 'TransformComponent',
  'fields': {
    'position': {'x': x, 'y': y},
    'rotation': 0.0,
    'scale': {'x': 1.0, 'y': 1.0, 'z': 1.0},
  },
};

Map<String, dynamic> _follow({int priority = 0, bool enabled = true}) => {
  'type': 'CameraFollowComponent',
  'fields': {
    'enabled': enabled,
    'lookaheadDistance': 140.0,
    'deadZoneWidth': 128.0,
    'deadZoneHeight': 72.0,
    'priority': priority,
  },
};

Map<String, dynamic> _v2(
  List<Map<String, dynamic>> entities, [
  MigrationHooks? hooks,
]) => const V1ToV2().apply(
  jsonCopy({'version': 1, 'name': 's', 'entities': entities}),
  MigrationRun(hooks ?? MigrationHooks.none),
);

Map<String, dynamic> _named(Map<String, dynamic> scene, String name) =>
    (scene['entities'] as List).cast<Map<String, dynamic>>().firstWhere(
      (e) => e['name'] == name,
    );

List<Object?> _types(Map<String, dynamic> entity) => [
  for (final c in entity['components'] as List) (c as Map)['type'],
];

Map _fields(Map<String, dynamic> entity, String type) =>
    (entity['components'] as List).cast<Map>().firstWhere(
          (c) => c['type'] == type,
        )['fields']
        as Map;

void main() {
  test('a camera becomes a virtual camera following the old target, framed '
      'and confined', () {
    final out = _v2([
      {
        'name': 'Hero',
        'components': [_transform(0, 0), _follow()],
      },
      {
        'name': 'Cam',
        'components': [
          _transform(0, 0),
          {
            'type': 'CameraComponent',
            'fields': {
              'zoom': 2.0,
              'boundsLeft': 0,
              'boundsTop': 0,
              'boundsWidth': 1000,
              'boundsHeight': 500,
            },
          },
        ],
      },
    ]);
    final cam = _named(out, 'Cam');
    expect(_types(cam), [
      'TransformComponent',
      'VirtualCameraComponent',
      'CameraFramingComponent',
      'CameraConfinerComponent',
    ]);
    final virtual = _fields(cam, 'VirtualCameraComponent');
    expect([virtual['followName'], virtual['zoom']], ['Hero', 2.0]);
    final framing = _fields(cam, 'CameraFramingComponent');
    // 128 world units of a 1280-wide view at zoom 2: a fifth of it.
    expect(framing['deadZoneWidth'], closeTo(0.2, 1e-9));
    expect(framing['deadZoneHeight'], closeTo(0.2, 1e-9));
    expect(framing['lookaheadTime'], 0.25);
    expect(_fields(cam, 'CameraConfinerComponent')['boundsName'], 'CamBounds');
    final bounds = _named(out, 'CamBounds');
    expect(_fields(bounds, 'CameraBoundsComponent'), {
      'width': 1000,
      'height': 500,
    });
    expect(_fields(bounds, 'TransformComponent')['position'], {
      'x': 500,
      'y': 250,
    });
    expect(_types(_named(out, 'Hero')), ['TransformComponent']);
  });

  test("the old default bounds, never applied, don't become a confiner", () {
    final out = _v2([
      {
        'name': 'Cam',
        'components': [
          {
            'type': 'CameraComponent',
            'fields': {
              'boundsLeft': 0,
              'boundsTop': 0,
              'boundsWidth': 4000,
              'boundsHeight': 800,
            },
          },
        ],
      },
    ]);
    expect(_types(_named(out, 'Cam')), ['VirtualCameraComponent']);
    expect((out['entities'] as List), hasLength(1));
  });

  test('a follow with no camera gets a MainCamera on the lowest-priority '
      'enabled target', () {
    final out = _v2([
      {
        'name': 'Off',
        'components': [_transform(0, 0), _follow(priority: -5, enabled: false)],
      },
      {
        'name': 'Second',
        'components': [_transform(1, 1), _follow(priority: 3)],
      },
      {
        'name': 'First',
        'components': [_transform(640, 360), _follow(priority: 1)],
      },
    ]);
    final camera = _named(out, 'MainCamera');
    expect(_fields(camera, 'TransformComponent')['position'], {
      'x': 640.0,
      'y': 360.0,
    });
    expect(_fields(camera, 'VirtualCameraComponent')['followName'], 'First');
  });

  test("a package's entity rule runs on each entity", () {
    final seen = <Object?>[];
    final hooks = MigrationHooks();
    hooks.perEntity(1).add((entity, scene) => seen.add(entity['name']));
    _v2([
      {'name': 'A', 'components': <Object>[]},
      {'name': 'B', 'components': <Object>[]},
    ], hooks);
    expect(seen, ['A', 'B']);
  });
}
