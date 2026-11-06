// v6 → v7: tags and targets — a tag list, a spawner by name, and each
// name-else-tag pair one target, kept as it behaved.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/foundation/json_reading.dart';
import 'package:just_game_engine_formats/src/migration/migration_run.dart';
import 'package:just_game_engine_formats/src/scene/migrations/v6_to_v7.dart';
import 'package:test/test.dart';

(Map<String, dynamic>, MigrationRun) _v7(
  List<Map<String, dynamic>> entities, [
  MigrationHooks? hooks,
]) {
  final run = MigrationRun(hooks ?? MigrationHooks.none);
  final out = const V6ToV7().apply(
    jsonCopy({'version': 6, 'entities': entities}),
    run,
  );
  return (out, run);
}

Map _fields(Map<String, dynamic> scene, String name, String type) =>
    ((scene['entities'] as List).cast<Map>().firstWhere(
                  (e) => e['name'] == name,
                )['components']
                as List)
            .cast<Map>()
            .firstWhere((c) => c['type'] == type)['fields']
        as Map;

Map<String, dynamic> _entity(String name, String type, Map fields) => {
  'name': name,
  'components': [
    {'type': type, 'fields': fields},
  ],
};

void main() {
  test('a tag becomes a list, a spawn names its spawner, in place', () {
    final (out, _) = _v7([
      _entity('Goblin', 'TagComponent', {'tag': ' enemy ', 'x': 1}),
      _entity('Start', 'SpawnComponent', {'tag': 'player', 'facing': 1}),
      _entity('Plain', 'TagComponent', {'tag': '  '}),
    ]);
    expect(_fields(out, 'Goblin', 'TagComponent'), {
      'tags': ['enemy'],
      'x': 1,
    });
    expect(_fields(out, 'Start', 'SpawnComponent').keys, ['spawner', 'facing']);
    expect(_fields(out, 'Plain', 'TagComponent'), {'tags': <Object>[]});
  });

  test('a name and a tag become one target: the name if it is there, else '
      'the tag, and a note says which', () {
    final (out, run) = _v7([
      _entity('Hero', 'TransformComponent', {}),
      _entity('Cam', 'VirtualCameraComponent', {
        'followName': 'Hero',
        'followTag': 'player',
        'zoom': 1.0,
      }),
      _entity('Trigger', 'CameraTriggerComponent', {
        'targetName': 'Nobody',
        'targetTag': 'player',
      }),
      _entity('Door', 'TimelineTriggerComponent', {'targetTag': 'player'}),
    ]);
    expect(_fields(out, 'Cam', 'VirtualCameraComponent'), {
      'follow': {'name': 'Hero'},
      'zoom': 1.0,
    });
    expect(_fields(out, 'Trigger', 'CameraTriggerComponent'), {
      'target': {'tag': 'player'},
    });
    expect(_fields(out, 'Door', 'TimelineTriggerComponent'), {
      'target': {'tag': 'player'},
    });
    expect(run.notes.map((n) => n.fromVersion), [6, 6]);
    expect(run.notes.first.message, contains('kept the entity "Hero"'));
    expect(run.notes.last.message, contains('nothing in the scene'));
  });

  test("a package's own pair becomes a target too", () {
    final hooks = MigrationHooks()
      ..targetPairs['KitAimComponent'] = ('aimName', 'aimTag', 'aim');
    final (out, _) = _v7([
      _entity('Turret', 'KitAimComponent', {'aimTag': 'boss', 'speed': 2}),
    ], hooks);
    expect(_fields(out, 'Turret', 'KitAimComponent'), {
      'aim': {'tag': 'boss'},
      'speed': 2,
    });
  });
}
