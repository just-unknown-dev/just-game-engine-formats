// Reading saved JSON, the same way in every format:
// - what the formats hand back is typed as `jsonDecode` types a file, so it
//   can be edited in place like one: no `const` maps, no
//   `Map<String, double>` that refuses a string;
// - a broken file — a version that is not a whole number, a value of the
//   wrong type — is a FormatException from every reader, never a
//   TypeError, so the engine, the editor and `just` report it as a file
//   they can't read. The `problems` lists say what is wrong instead of
//   throwing.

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

Matcher _formatError(String part) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  group('typed as a decoded file', () {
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
        [
          'RigidBody2DComponent',
          'Collider2DComponent',
          'FixedJoint2DComponent',
        ],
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
  });

  group('versions', () {
    test('a version that is not a whole number from 0 up is refused', () {
      for (final bad in <Object>['9', -1, 2.5, double.infinity, true]) {
        expect(
          () => SceneFormat.versionOf({'version': bad}),
          _formatError('not a format version'),
          reason: '$bad',
        );
      }
      expect(SceneFormat.versionOf({'version': 7.0}), 7);
      expect(
        () => SceneFormat.migrate({'version': '9'}),
        _formatError('"version" is "9"'),
      );
    });

    test('every versioned file reads its version the same way', () {
      final readers = <String, int Function(Map<String, dynamic>)>{
        'formatVersion': TimelineFormat.versionOf,
        'version': AnimatorGraph.versionOf,
      };
      readers.forEach((key, versionOf) {
        expect(() => versionOf({key: 'x'}), throwsFormatException);
      });
      for (final versionOf in [
        TagsFile.versionOf,
        PhysicsLayersFile.versionOf,
      ]) {
        expect(versionOf({}), 1);
        expect(() => versionOf({'version': '1'}), throwsFormatException);
      }
      expect(AnimatorGraph.versionOf({}), 1);
      expect(TimelineFormat.versionOf({}), 1);
      expect(
        () => TagsFile.read({'version': '1', 'tags': <Object>[]}),
        throwsFormatException,
      );
      expect(
        () => PhysicsLayersFile.read({'version': 1.5}),
        throwsFormatException,
      );
    });
  });

  group('values of the wrong type', () {
    test('in a scene, name the step that found them', () {
      Map<String, dynamic> v7(Map<String, dynamic> fields) => {
        'version': 7,
        'entities': [
          {
            'name': 'E',
            'components': [
              {'type': 'PhysicsBodyComponent', 'fields': fields},
            ],
          },
        ],
      };
      expect(
        () => SceneFormat.migrate(v7({'categoryBits': 'x'})),
        _formatError('Scene format v7 to v8'),
      );
      expect(
        () => SceneFormat.migrate({
          'version': 2,
          'entities': [
            {
              'components': [
                {
                  'type': 'AnimatedSpriteComponent',
                  'fields': {'jsonPath': 3},
                },
              ],
            },
          ],
        }),
        _formatError('Scene format v2 to v3'),
      );
      // A number JSON can only read as infinity is no mask: the defaults.
      final out = SceneFormat.migrate(
        v7({'categoryBits': double.infinity, 'maskBits': double.infinity}),
      );
      final rigid =
          ((out['entities'] as List).single['components'] as List).first;
      expect(rigid['fields']['layer'], 0);
      expect(rigid['fields']['collidesWith'], isNull);
    });

    test('in a timeline', () {
      expect(
        () => TimelineFormat.migrate({
          'tracks': [
            {
              'kind': 'property',
              'component': 'TransformComponent',
              'field': 'rotation',
              'channel': 3,
            },
          ],
        }),
        _formatError('Timeline format v1 to v2'),
      );
    });

    test('in an animator graph', () {
      expect(
        () => AnimatorGraph.fromJson({
          'states': [
            {'name': 3},
          ],
        }),
        _formatError('Animator graph'),
      );
      expect(() => AnimatorGraph.parse('[]'), _formatError('is a JSON object'));
      // Infinity (`1e400` in a file) is no whole number: the default.
      final graph = AnimatorGraph.fromJson({
        'parameters': [
          {'name': 'n', 'type': 'int', 'default': double.infinity},
        ],
        'transitions': [
          {'from': 'a', 'to': 'b', 'priority': double.infinity},
        ],
      });
      expect(graph.parameters.single.initialValue, 0);
      expect(graph.transitions.single.priority, 0);
    });

    test('in the physics layers, which problems() reports', () {
      final json = {
        'version': 1,
        'layers': [
          {'index': '3'},
        ],
      };
      expect(
        () => PhysicsLayersFile.read(json),
        _formatError('Physics layers'),
      );
      expect(PhysicsLayersFile.problems(json), [
        'layers[0] has an index that is not a number.',
      ]);
      final layers = PhysicsLayersFile.read({
        'layers': [
          {
            'index': 2,
            'ignores': [double.infinity, 1],
          },
          {'index': double.infinity},
        ],
      });
      expect(layers.single.index, 2);
      expect(layers.single.ignores, [1]);
    });
  });
}
