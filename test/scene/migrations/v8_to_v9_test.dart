// v8 → v9: one physics model for 2-D and 3-D — a body becomes a rigid body
// and a collider under the 3-D names, every setting written out, and the
// joints renamed with their target named.

import 'dart:math' as math;

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/foundation/json_reading.dart';
import 'package:just_game_engine_formats/src/migration/migration_run.dart';
import 'package:just_game_engine_formats/src/scene/migrations/v8_to_v9.dart';
import 'package:test/test.dart';

List<Map> _v9(List<Map<String, dynamic>> components) {
  final out = const V8ToV9().apply(
    jsonCopy({
      'version': 8,
      'entities': [
        {'name': 'E', 'components': components},
      ],
    }),
    MigrationRun(MigrationHooks.none),
  );
  return ((out['entities'] as List).single['components'] as List).cast<Map>();
}

void main() {
  test('a body becomes a rigid body and a collider, old defaults kept', () {
    final [rigid, collider] = _v9([
      {
        'type': 'PhysicsBodyComponent',
        'fields': {
          'shape': {
            'kind': 'circle',
            'radius': 8.0,
            'center': {'dx': 1.0, 'dy': 2.0},
          },
          'offset': {'dx': 10.0, 'dy': 0.0},
          'drag': 0.5,
          'isBullet': true,
          'fixedRotation': true,
          'isOneWay': true,
        },
      },
    ]);
    expect(rigid['type'], 'RigidBody2D');
    final r = rigid['fields'] as Map;
    expect(r['linearDamping'], 0.5);
    expect(r['continuousCollision'], isTrue);
    expect(r['lockRotation'], isTrue);
    expect(r['restitution'], 0.8, reason: 'the old default, written out');
    expect(collider['type'], 'Collider2D');
    expect(collider['fields'], {
      'shape': 'circle',
      'radius': 8.0,
      'offset': {'dx': 11.0, 'dy': 2.0},
      'oneWay': true,
      'oneWayDirection': 'fromAbove',
      'showDebugOutline': true,
    });
  });

  test("shapes become the collider's own fields", () {
    Map collider(Map<String, dynamic> shape) =>
        _v9([
              {
                'type': 'PhysicsBodyComponent',
                'fields': {'shape': shape},
              },
            ]).last['fields']
            as Map;

    expect(collider({'kind': 'rectangle', 'width': 40.0, 'height': 10.0}), {
      'shape': 'box',
      'size': {'x': 40.0, 'y': 10.0},
      'offset': {'dx': 0.0, 'dy': 0.0},
      'oneWay': false,
      'oneWayDirection': 'fromAbove',
      'showDebugOutline': true,
    });
    final capsule = collider({
      'kind': 'capsule',
      'center1': {'dx': 0.0, 'dy': -10.0},
      'center2': {'dx': 0.0, 'dy': 10.0},
      'radius': 5.0,
    });
    expect(
      [capsule['shape'], capsule['radius'], capsule['height']],
      ['capsule', 5.0, 30.0],
    );
    expect(capsule['rotation'], closeTo(0, 1e-12), reason: 'upright');
    final sideways = collider({
      'kind': 'capsule',
      'center1': {'dx': -10.0, 'dy': 0.0},
      'center2': {'dx': 10.0, 'dy': 0.0},
      'radius': 5.0,
    });
    expect((sideways['rotation'] as num).abs(), closeTo(math.pi / 2, 1e-12));
    final chain = collider({
      'kind': 'chain',
      'vertices': [
        {'dx': 0.0, 'dy': 0.0},
        {'dx': 5.0, 'dy': 1.0},
      ],
      'loop': true,
    });
    expect(chain['points'], [
      {'dx': 0.0, 'dy': 0.0},
      {'dx': 5.0, 'dy': 1.0},
    ]);
    expect(chain['loop'], isTrue);
  });

  test('joints take their 2-D names and name their target', () {
    final [joint] = _v9([
      {
        'type': 'WeldJointComponent',
        'fields': {
          'targetEntityName': ' Door ',
          'localAnchorA': {'dx': 1.0, 'dy': 0.0},
          'enableLimit': true,
        },
      },
    ]);
    expect(joint['type'], 'FixedJoint2D');
    expect(joint['fields'], {
      'connectedBody': {'name': 'Door'},
      'anchor': {'dx': 1.0, 'dy': 0.0},
      'useLimits': true,
      'enabled': true,
    });
  });
}
