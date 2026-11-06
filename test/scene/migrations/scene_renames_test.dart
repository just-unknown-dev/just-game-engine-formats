// A package renames a saved component (or a field) whenever it likes, so its
// renames are applied on every load, whatever the scene's version: to the
// components, to what a prefab instance names, and to the timelines a scene
// keeps inline. A scene already at the current format is no exception.

import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

/// A kit that renamed its collectible twice, and one of its fields.
MigrationHooks _kit() => MigrationHooks()
  ..renamedTypes.addAll({
    'CoinComponent': 'CollectibleComponent',
    'CollectibleComponent': 'Pickup2DComponent',
  })
  ..renamedFields['Pickup2DComponent'] = {'value': 'points'};

Map<String, dynamic> _component(String type, [Map<String, dynamic>? fields]) =>
    {'type': type, 'fields': fields ?? <String, dynamic>{}};

Map<String, dynamic> _scene(
  List<Map<String, dynamic>> entities, {
  int version = SceneFormat.current,
}) => {'version': version, 'name': 's', 'entities': entities};

List<Map> _components(Map<String, dynamic> scene, [int entity = 0]) =>
    ((scene['entities'] as List)[entity]['components'] as List).cast<Map>();

void main() {
  test('a current scene saving an old kit name loads with the new one', () {
    final saved = _scene([
      {
        'name': 'Coin',
        'components': [
          _component('TransformComponent'),
          _component('CollectibleComponent', {
            'value': 10,
            'kind': 'coin',
            'respawns': false,
          }),
        ],
      },
    ]);
    final before = jsonEncode(saved);
    final result = SceneFormat.migrateWithReport(saved, hooks: _kit());
    expect(jsonEncode(saved), before, reason: 'the input is never changed');
    expect(result.migrated, isTrue);
    expect(result.fromVersion, SceneFormat.current);
    expect(result.scene['version'], SceneFormat.current);
    final pickup = _components(result.scene)[1];
    expect(pickup['type'], 'Pickup2DComponent');
    expect((pickup['fields'] as Map).keys, ['points', 'kind', 'respawns']);
    expect(pickup['fields'], {'points': 10, 'kind': 'coin', 'respawns': false});
  });

  test('a chain of renames ends at the newest name', () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Old',
          'components': [_component('CoinComponent')],
        },
        {
          'name': 'Newer',
          'components': [_component('CollectibleComponent')],
        },
        {
          'name': 'Newest',
          'components': [_component('Pickup2DComponent')],
        },
      ]),
      hooks: _kit(),
    );
    for (var i = 0; i < 3; i++) {
      expect(_components(out, i).single['type'], 'Pickup2DComponent');
    }
  });

  test("what a current scene's prefab instance names is renamed too", () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Chest',
          'prefab': {
            'path': 'assets/prefabs/chest.prefab.json',
            'overrides': [
              {
                'target': 'c1',
                'component': 'CollectibleComponent',
                'field': 'value',
                'value': 50,
              },
            ],
            'addedComponents': [
              {
                'target': 'c2',
                'component': _component('CoinComponent', {'value': 1}),
              },
            ],
            'removedComponents': [
              {
                'target': 'c3',
                'types': ['CollectibleComponent', 'TransformComponent'],
              },
            ],
          },
        },
      ]),
      hooks: _kit(),
    );
    final block = (out['entities'] as List).single['prefab'] as Map;
    expect((block['overrides'] as List).single, {
      'target': 'c1',
      'component': 'Pickup2DComponent',
      'field': 'points',
      'value': 50,
    });
    expect((block['addedComponents'] as List).single['component'], {
      'type': 'Pickup2DComponent',
      'fields': {'points': 1},
    });
    expect((block['removedComponents'] as List).single['types'], [
      'Pickup2DComponent',
      'TransformComponent',
    ]);
    // It reads as an instance, by the new names.
    final instance = PrefabInstance.fromJson(block);
    expect(instance.addedComponents['c2']!.single['type'], 'Pickup2DComponent');
  });

  test("a current scene's inline timelines key the new names", () {
    Map<String, dynamic> spin() => {
      'formatVersion': TimelineFormat.current,
      'tracks': [
        {
          'kind': 'property',
          'component': 'CollectibleComponent',
          'field': 'value',
          'keys': <Object>[],
        },
      ],
    };
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Coin',
          'components': [
            _component('TimelinePlayerComponent', {'inline': spin()}),
          ],
        },
        {
          'name': 'Chest',
          'prefab': {
            'path': 'assets/prefabs/chest.prefab.json',
            'overrides': [
              {
                'target': 'c1',
                'component': 'TimelinePlayerComponent',
                'field': 'inline',
                'value': spin(),
              },
            ],
            'addedComponents': [
              {
                'target': 'c2',
                'component': _component('TimelinePlayerComponent', {
                  'inline': spin(),
                }),
              },
            ],
          },
        },
      ]),
      hooks: _kit(),
    );
    final block = (out['entities'] as List)[1]['prefab'] as Map;
    final timelines = [
      (_components(out).single['fields'] as Map)['inline'],
      (block['overrides'] as List).single['value'],
      (((block['addedComponents'] as List).single['component'] as Map)['fields']
          as Map)['inline'],
    ].cast<Map>();
    for (final t in timelines) {
      expect((t['tracks'] as List).single['component'], 'Pickup2DComponent');
      expect((t['tracks'] as List).single['field'], 'points');
    }
  });

  test('an inline timeline left at an older format comes up to date, '
      'even with no package rules', () {
    final saved = _scene([
      {
        'name': 'Lift',
        'components': [
          _component('TimelinePlayerComponent', {
            'inline': {
              'formatVersion': 2,
              'tracks': [
                {'kind': 'property', 'component': 'Light2D', 'field': 'colour'},
              ],
            },
          }),
        ],
      },
    ]);
    final result = SceneFormat.migrateWithReport(saved);
    expect(result.migrated, isTrue);
    final inline =
        (_components(result.scene).single['fields'] as Map)['inline'];
    expect(inline['formatVersion'], TimelineFormat.current);
    expect((inline['tracks'] as List).single['component'], 'Light2DComponent');
  });

  test('a current scene naming none of them is returned as it is', () {
    final saved = _scene([
      {
        'name': 'Coin',
        'components': [
          _component('TransformComponent'),
          _component('TimelinePlayerComponent', {
            'inline': {
              'formatVersion': TimelineFormat.current,
              'tracks': <Object>[],
            },
          }),
        ],
      },
      {
        'name': 'Chest',
        'prefab': {'path': 'assets/prefabs/chest.prefab.json'},
      },
    ]);
    final result = SceneFormat.migrateWithReport(saved, hooks: _kit());
    expect(identical(result.scene, saved), isTrue);
    expect(result.migrated, isFalse);
  });

  test("an older scene takes them after its steps; a package's rule for an "
      'older step reads the name the file had', () {
    final hooks = _kit();
    final seen = <String>[];
    hooks.perType(9)['CoinComponent'] = (fields) => seen.add('v9');
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Coin',
          'components': [
            _component('CoinComponent', {'value': 5}),
          ],
        },
      ], version: 9),
      hooks: hooks,
    );
    expect(seen, ['v9']);
    expect(out['version'], SceneFormat.current);
    expect(_components(out).single, {
      'type': 'Pickup2DComponent',
      'fields': {'points': 5},
    });
  });

  test('what comes out can be edited in place, as a decoded file', () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Coin',
          'components': [
            _component('CollectibleComponent', {'value': 1}),
          ],
        },
      ]),
      hooks: _kit(),
    );
    final fields = _components(out).single['fields'] as Map<String, dynamic>;
    fields['points'] = 'any JSON value';
    (out['entities'] as List).add(<String, dynamic>{});
  });

  test('a file that lists entities as a scene does takes them too, with no '
      'version', () {
    final screen = <String, dynamic>{
      'format': 1,
      'name': 'hud',
      'entities': [
        {
          'name': 'Score',
          'components': [
            _component('CollectibleComponent', {'value': 1}),
          ],
        },
      ],
    };
    final before = jsonEncode(screen);
    final out = SceneFormat.renameComponents(screen, hooks: _kit());
    expect(jsonEncode(screen), before, reason: 'the input is never changed');
    expect(out.keys, ['format', 'name', 'entities']);
    expect(_components(out).single, {
      'type': 'Pickup2DComponent',
      'fields': {'points': 1},
    });
    expect(
      identical(SceneFormat.renameComponents(out, hooks: _kit()), out),
      isTrue,
    );
    expect(
      identical(
        SceneFormat.renameComponents(screen, hooks: MigrationHooks.none),
        screen,
      ),
      isTrue,
    );
  });

  test('renames that loop are a StateError', () {
    final hooks = MigrationHooks()..renamedTypes.addAll({'A': 'B', 'B': 'A'});
    expect(
      () => SceneFormat.migrate(_scene([]), hooks: hooks),
      throwsStateError,
    );
  });
}
