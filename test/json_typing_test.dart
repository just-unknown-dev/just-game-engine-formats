// What the formats hand back is typed as `jsonDecode` types a file, so it
// can be edited in place like one: no `const` maps, no `Map<String, double>`
// that refuses a string.

import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

/// Where in [value] a map or list would refuse a JSON value written to it.
List<String> _unwritable(Object? value, [String at = r'$']) {
  final out = <String>[];
  if (value is Map) {
    try {
      (value as dynamic)['\u0000probe'] = Object();
      value.remove('\u0000probe');
    } on Object {
      out.add('$at (${value.runtimeType})');
    }
    for (final e in value.entries) {
      out.addAll(_unwritable(e.value, '$at.${e.key}'));
    }
  } else if (value is List) {
    try {
      (value as dynamic).add(Object());
      value.removeLast();
    } on Object {
      out.add('$at (${value.runtimeType})');
    }
    for (var i = 0; i < value.length; i++) {
      out.addAll(_unwritable(value[i], '$at[$i]'));
    }
  }
  return out;
}

Map<String, dynamic> _decode(String text) =>
    jsonDecode(text) as Map<String, dynamic>;

void main() {
  test('a v8 body and joint, migrated, can be edited in place', () {
    final scene = _decode('''
      {"version": 8, "name": "s", "entities": [{"name": "B", "components": [
        {"type": "PhysicsBodyComponent",
         "fields": {"shape": {"kind": "rectangle", "width": 10, "height": 4}}},
        {"type": "WeldJointComponent", "fields": {"targetEntityName": "A"}}
      ]}]}''');
    final out = SceneFormat.migrate(scene);
    expect(_unwritable(out), isEmpty);
    final body = (out['entities'] as List).single['components'] as List;
    expect(
      [for (final c in body) c['type']],
      ['RigidBody2DComponent', 'Collider2DComponent', 'FixedJoint2DComponent'],
    );
  });

  test('a v0 scene, migrated all the way, can be edited in place', () {
    final scene = _decode('''
      {"entities": [
        {"name": "Cam", "components": [{"type": "CameraComponent", "zoom": 2,
          "boundsLeft": 0, "boundsTop": 0, "boundsWidth": 100,
          "boundsHeight": 50}]},
        {"name": "P", "components": [{"type": "CameraFollowComponent"},
          {"type": "TransformComponent", "position": {"dx": 1, "dy": 2},
           "scale": 2},
          {"type": "AnimationControllerComponent", "keyframes": [
            {"time": 0, "posX": 0, "easing": "easeIn"}, {"time": 1, "posX": 5}
          ]}]}
      ]}''');
    expect(_unwritable(SceneFormat.migrate(scene)), isEmpty);
  });

  test("what a package's hook builds is copied too", () {
    final hooks = MigrationHooks();
    hooks.perEntity(8).add((entity, scene) {
      entity['kit'] = const {'speed': 1.0};
    });
    final out = SceneFormat.migrate({
      'version': 8,
      'entities': [
        {'name': 'E', 'components': <Object>[]},
      ],
    }, hooks: hooks);
    expect(_unwritable(out), isEmpty);
    expect((out['entities'] as List).single['kit'], {'speed': 1.0});
  });

  test('the starters can be edited in place', () {
    expect(_unwritable(SceneStarters.twoD('a')), isEmpty);
    expect(_unwritable(SceneStarters.threeD('b')), isEmpty);
    // A new map each time: editing one leaves the next alone.
    (SceneStarters.twoD('a')['entities'] as List).clear();
    expect(SceneStarters.twoD('a')['entities'], hasLength(3));
  });

  test('a migrated timeline can be edited in place', () {
    final out = TimelineFormat.migrate(
      _decode('''
        {"tracks": [{"kind": "property", "component": "TransformComponent",
          "field": "rotationX", "keys": [{"t": 0, "v": 1}]}]}'''),
    );
    expect(_unwritable(out), isEmpty);
    expect((out['tracks'] as List).single['channel'], 'x');
  });
}
