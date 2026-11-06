// Scene v10 → v11: every component's name ends in `Component`, tagged 2D
// or 3D when it has both versions, and some fields take new names. Covers
// the engine's renames, a package's own, what a prefab instance names, and
// the timelines a v10 scene keeps inline.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

Map<String, dynamic> _scene(List<Map<String, dynamic>> entities) => {
  'version': 10,
  'name': 's',
  'entities': entities,
};

Map<String, dynamic> _component(String type, [Map<String, dynamic>? fields]) =>
    {'type': type, 'fields': fields ?? <String, dynamic>{}};

List<Map> _components(Map<String, dynamic> scene) =>
    ((scene['entities'] as List).single['components'] as List).cast<Map>();

void main() {
  test('the engine\'s components get their v11 names', () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'A',
          'components': [
            _component('TransformComponent'),
            _component('RigidBody2D'),
            _component('LightComponent', {'range': 4}),
            _component('CircleComponent'),
            _component('Cube3D'),
          ],
        },
      ]),
    );
    expect(out['version'], 11);
    expect(
      [for (final c in _components(out)) c['type']],
      [
        'TransformComponent',
        'RigidBody2DComponent',
        'Light3DComponent',
        'Circle2DComponent',
        'Cube3DComponent',
      ],
    );
    expect(_components(out)[2]['fields'], {'range': 4});
  });

  test('a prefab instance names the components it changes by v11 names', () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Lamp',
          'prefab': {
            'path': 'assets/prefabs/lamp.prefab.json',
            'overrides': [
              {
                'target': 'b1',
                'component': 'LightComponent',
                'field': 'range',
                'value': 9,
              },
            ],
            'addedComponents': [
              {'target': 'a1', 'component': _component('Collider3D')},
            ],
            'removedComponents': [
              {
                'target': 'a1',
                'types': ['RigidBody3D', 'TransformComponent'],
              },
            ],
          },
        },
      ]),
    );
    final block = (out['entities'] as List).single['prefab'] as Map;
    expect(
      (block['overrides'] as List).single['component'],
      'Light3DComponent',
    );
    expect(
      ((block['addedComponents'] as List).single['component'] as Map)['type'],
      'Collider3DComponent',
    );
    expect((block['removedComponents'] as List).single['types'], [
      'RigidBody3DComponent',
      'TransformComponent',
    ]);
  });

  test('a field its twin names otherwise gets the twin\'s name', () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'A',
          'components': [
            _component('Light2D', {
              'colour': 4294901760,
              'castsShadows': false,
              'radius': 99,
            }),
            _component('AudioSourceComponent', {'is3d': true}),
            _component('Material2D', {
              'material': 'm.material2d.json',
              'overrides': {
                'tint.colour': 4294901760,
                'dissolve.edgeColour': 4278190335,
                'flash.amount': 0.5,
              },
            }),
            _component('ScreenMaterial', {
              'overrides': {'vignette.colour': 4278190080},
            }),
          ],
        },
      ]),
    );
    final c = _components(out);
    expect(c[0], {
      'type': 'Light2DComponent',
      'fields': {'color': 4294901760, 'castShadows': false, 'radius': 99},
    });
    expect((c[0]['fields'] as Map).keys, [
      'color',
      'castShadows',
      'radius',
    ], reason: 'each renamed where it was');
    expect(c[1]['fields'], {'is3D': true});
    expect(((c[2]['fields'] as Map)['overrides'] as Map).keys, [
      'tint.color',
      'dissolve.edgeColor',
      'flash.amount',
    ], reason: 'in order');
    expect((c[3]['fields'] as Map)['overrides'], {
      'vignette.color': 4278190080,
    });
  });

  test('a timeline trigger\'s actions are named as actions', () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Door',
          'components': [
            _component('TimelineTriggerComponent', {
              'onEnter': 'play',
              'onExit': 'reverse',
              'oneShot': true,
            }),
          ],
        },
      ]),
    );
    expect(_components(out).single['fields'], {
      'oneShot': true,
      'enterAction': 'play',
      'exitAction': 'reverse',
    });
    expect((_components(out).single['fields'] as Map).keys, [
      'enterAction',
      'exitAction',
      'oneShot',
    ], reason: 'each renamed where it was');
  });

  test('a prefab instance changes the twin\'s field names too', () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Lamp',
          'prefab': {
            'path': 'assets/prefabs/lamp.prefab.json',
            'overrides': [
              {
                'target': 'b1',
                'component': 'Light2D',
                'field': 'colour',
                'value': 1,
              },
              {
                'target': 'b1',
                'component': 'Material2D',
                'field': 'overrides',
                'value': {'glow.colour': 2},
              },
            ],
            'addedComponents': [
              {
                'target': 'a1',
                'component': _component('AudioSourceComponent', {'is3d': true}),
              },
            ],
          },
        },
      ]),
    );
    final block = (out['entities'] as List).single['prefab'] as Map;
    final overrides = (block['overrides'] as List).cast<Map>();
    expect(
      [overrides[0]['component'], overrides[0]['field']],
      ['Light2DComponent', 'color'],
    );
    expect(overrides[1]['value'], {'glow.color': 2});
    expect(
      ((block['addedComponents'] as List).single['component'] as Map)['fields'],
      {'is3D': true},
    );
  });

  test('a package renames its own; its v10 field rules read the v10 name', () {
    final hooks = MigrationHooks();
    hooks.renamedTypes['KitThing'] = 'KitThingComponent';
    hooks.perType(10)['KitThing'] = (fields) => fields['seen'] = true;
    final seen = <Object?>[];
    hooks.perEntity(10).add((entity, scene) {
      seen.addAll([
        for (final c in entity['components'] as List) (c as Map)['type'],
      ]);
    });
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'A',
          'components': [_component('KitThing')],
        },
      ]),
      hooks: hooks,
    );
    expect(_components(out).single, {
      'type': 'KitThingComponent',
      'fields': {'seen': true},
    });
    expect(seen, ['KitThingComponent']);
  });

  test('a renamed field keeps its place; an old key beside its new name '
      'goes', () {
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'A',
          'components': [
            _component('Light2D', {
              'colour': 1,
              'intensity': 2.0,
              'castsShadows': true,
            }),
            _component('AudioSourceComponent', {'is3d': false, 'is3D': true}),
          ],
        },
      ]),
    );
    final c = _components(out);
    expect((c[0]['fields'] as Map).keys, ['color', 'intensity', 'castShadows']);
    expect(c[1]['fields'], {'is3D': true}, reason: 'the stale key is gone');
  });

  test("an inline timeline is brought to format 3 with the packages' "
      'renames', () {
    Map<String, dynamic> inline() => {
      'formatVersion': 2,
      'duration': 1.0,
      'tracks': [
        {
          'kind': 'property',
          'component': 'MovingPlatformComponent',
          'field': 'speed',
          'keys': <Object>[],
        },
        {
          'kind': 'property',
          'component': 'Light2D',
          'field': 'colour',
          'keys': <Object>[],
        },
      ],
    };
    final hooks = MigrationHooks()
      ..renamedTypes['MovingPlatformComponent'] = 'MovingPlatform2DComponent';
    final out = SceneFormat.migrate(
      _scene([
        {
          'name': 'Lift',
          'components': [
            _component('TimelinePlayerComponent', {'inline': inline()}),
          ],
        },
        {
          'name': 'Lamp',
          'prefab': {
            'path': 'assets/prefabs/lamp.prefab.json',
            'overrides': [
              {
                'target': 'b1',
                'component': 'TimelinePlayerComponent',
                'field': 'inline',
                'value': inline(),
              },
            ],
            'addedComponents': [
              {
                'target': 'a1',
                'component': _component('TimelinePlayerComponent', {
                  'inline': inline(),
                }),
              },
            ],
          },
        },
      ]),
      hooks: hooks,
    );
    final entities = (out['entities'] as List).cast<Map>();
    final block = entities[1]['prefab'] as Map;
    final timelines = [
      ((entities[0]['components'] as List).single['fields'] as Map)['inline'],
      (block['overrides'] as List).single['value'],
      (((block['addedComponents'] as List).single['component'] as Map)['fields']
          as Map)['inline'],
    ].cast<Map>();
    for (final t in timelines) {
      expect(t['formatVersion'], TimelineFormat.current);
      expect(
        [
          for (final track in t['tracks'] as List)
            '${track['component']}.${track['field']}',
        ],
        ['MovingPlatform2DComponent.speed', 'Light2DComponent.color'],
      );
    }
  });
}
