// A broken file — a version that is not a whole number, a value of the
// wrong type — is a FormatException from every reader, never a TypeError,
// so the engine, the editor and `just` report it as a file they can't read.
// The `problems` lists say what is wrong instead of throwing.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

Matcher _formatError(String part) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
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
        () => TagsFile.parse({'version': '1', 'tags': <Object>[]}),
        throwsFormatException,
      );
      expect(
        () => PhysicsLayersFile.parse({'version': 1.5}),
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
        () => PhysicsLayersFile.parse(json),
        _formatError('Physics layers'),
      );
      expect(PhysicsLayersFile.problems(json), [
        'layers[0] has an index that is not a number.',
      ]);
      final layers = PhysicsLayersFile.parse({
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
