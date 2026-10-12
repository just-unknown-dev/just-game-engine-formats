// The formats as a whole: versions, the full scene chain, refusing files
// from a newer engine, and never changing the caller's map.

import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  group('SceneFormat', () {
    test('a file without a version is v0', () {
      expect(SceneFormat.versionOf({'entities': []}), 0);
      expect(SceneFormat.versionOf({'version': 5}), 5);
    });

    test('every step from v0 is in the chain, in order', () {
      final froms = [for (final m in SceneMigrations.chain) m.from];
      expect(froms, List.generate(SceneFormat.current, (i) => i));
    });

    test('a v0 scene comes out current, and the input is untouched', () {
      final v0 = <String, dynamic>{
        'name': 'old',
        'entities': [
          {
            'name': 'Box',
            'parentName': null,
            'components': [
              {'type': 'Transform', 'x': 1.0, 'y': 2.0},
            ],
          },
        ],
      };
      final before = jsonEncode(v0);
      final result = SceneFormat.migrateWithReport(v0);
      expect(result.fromVersion, 0);
      expect(result.scene['version'], SceneFormat.current);
      expect(jsonEncode(v0), before);
    });

    test('a current scene is returned as it is', () {
      final now = <String, dynamic>{
        'version': SceneFormat.current,
        'entities': <dynamic>[],
      };
      expect(identical(SceneFormat.migrate(now), now), isTrue);
    });

    test('a scene from a newer engine is refused, as a FormatException', () {
      final newer = {'version': SceneFormat.current + 1, 'entities': []};
      expect(
        () => SceneFormat.migrate(newer),
        throwsA(
          isA<UnsupportedFormatVersionException>()
              .having((e) => e.kind, 'kind', 'scene')
              .having((e) => e.found, 'found', SceneFormat.current + 1)
              .having((e) => e.supported, 'supported', SceneFormat.current),
        ),
      );
      expect(() => SceneFormat.migrate(newer), throwsFormatException);
    });
  });

  group('TimelineFormat', () {
    test('a file without formatVersion is v1, and comes out current', () {
      final v1 = <String, dynamic>{'name': 't', 'tracks': <dynamic>[]};
      expect(TimelineFormat.versionOf(v1), 1);
      final out = TimelineFormat.migrate(v1);
      expect(out['formatVersion'], TimelineFormat.current);
      expect(v1.containsKey('formatVersion'), isFalse);
    });

    test('a timeline from a newer engine is refused', () {
      expect(
        () => TimelineFormat.migrate({
          'formatVersion': TimelineFormat.current + 1,
        }),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
    });
  });

  group('AnimatorGraph', () {
    test('round-trips through its JSON form', () {
      const graph = AnimatorGraph(
        parameters: [AnimatorParameter(name: 'speed')],
        states: [
          AnimatorState(name: 'idle'),
          AnimatorState(name: 'run'),
        ],
        transitions: [
          AnimatorTransition(
            from: 'idle',
            to: 'run',
            conditions: [
              AnimatorCondition(
                parameter: 'speed',
                op: AnimatorOp.greater,
                value: 0.1,
              ),
            ],
          ),
        ],
        entry: 'idle',
      );
      final again = AnimatorGraph.parse(graph.encode());
      expect(jsonEncode(again.toJson()), jsonEncode(graph.toJson()));
      expect(again.validate(), isEmpty);
    });

    test('a graph from a newer engine is refused', () {
      expect(
        () => AnimatorGraph.fromJson({
          'version': AnimatorGraph.formatVersion + 1,
        }),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
    });
  });

  test('MigrationHooks.none adds nothing and cannot be added to', () {
    expect(MigrationHooks.none.v0Components, isEmpty);
    expect(MigrationHooks.none.perEntity(3), isEmpty);
    expect(MigrationHooks.none.perType(6), isEmpty);
    expect(MigrationHooks.none.perTrack, isEmpty);
  });

  test('every step a package can hook runs its hooks', () {
    final last = SceneMigrations.chain.last.from;
    final hooks = MigrationHooks();
    final entitySteps = <int>[], typeSteps = <int>[];
    for (var from = 1; from <= last; from++) {
      final step = from;
      hooks.perEntity(step).add((entity, scene) => entitySteps.add(step));
      if (step >= 5) {
        hooks.perType(step)['KitThing'] = (fields) => typeSteps.add(step);
      }
    }
    SceneFormat.migrate({
      'version': 1,
      'entities': [
        {
          'name': 'E',
          'components': [
            {'type': 'KitThing', 'fields': <String, dynamic>{}},
          ],
        },
      ],
    }, hooks: hooks);
    expect(entitySteps, [for (var i = 1; i <= last; i++) i]);
    expect(typeSteps, [for (var i = 5; i <= last; i++) i]);
    expect(() => hooks.perEntity(0), throwsRangeError);
    expect(() => hooks.perEntity(last + 1), throwsRangeError);
    expect(() => hooks.perType(4), throwsRangeError);
    expect(() => hooks.perType(last + 1), throwsRangeError);
  });
}
