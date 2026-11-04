// Scene v10 → v11 and timeline v2 → v3: every component's name ends in
// `Component`, tagged 2D or 3D when it has both versions. Covers the
// engine's renames, a package's own, the types a prefab instance names, and
// prefab files with instances of other prefabs.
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

  test('every v11 name ends in Component, and no two old names share one', () {
    final names = V10ToV11.renames.values.toList();
    expect(names.where((n) => !n.endsWith('Component')), isEmpty);
    expect(names.toSet(), hasLength(names.length));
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
      'fields': {'radius': 99, 'color': 4294901760, 'castShadows': false},
    });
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

  test('no hooks: nothing to add a rename to', () {
    expect(MigrationHooks.none.renamedTypes, isEmpty);
    expect(
      () => MigrationHooks.none.renamedTypes['A'] = 'AComponent',
      throwsUnsupportedError,
    );
  });

  test('a timeline keys a renamed component by its new name', () {
    final hooks = MigrationHooks()
      ..renamedTypes['KitThing'] = 'KitThingComponent';
    final out = TimelineFormat.migrate({
      'formatVersion': 2,
      'tracks': [
        {'kind': 'property', 'component': 'Light2D', 'field': 'intensity'},
        {'kind': 'property', 'component': 'KitThing', 'field': 'speed'},
        {
          'kind': 'property',
          'component': 'TransformComponent',
          'field': 'position',
        },
      ],
    }, hooks: hooks);
    expect(out['formatVersion'], 3);
    expect(
      [for (final t in out['tracks'] as List) (t as Map)['component']],
      ['Light2DComponent', 'KitThingComponent', 'TransformComponent'],
    );
  });

  test('a timeline keys a renamed field by its new name', () {
    final out = TimelineFormat.migrate({
      'formatVersion': 2,
      'tracks': [
        {'kind': 'property', 'component': 'Light2D', 'field': 'colour'},
        {
          'kind': 'property',
          'component': 'Light2DComponent',
          'field': 'castsShadows',
        },
        {
          'kind': 'property',
          'component': 'AudioSourceComponent',
          'field': 'is3d',
        },
        {'kind': 'property', 'component': 'Light2D', 'field': 'radius'},
      ],
    });
    expect(
      [for (final t in out['tracks'] as List) (t as Map)['field']],
      ['color', 'castShadows', 'is3D', 'radius'],
    );
  });

  test('a v10 prefab file renames its components and its instances\' '
      'changes', () {
    final file = PrefabFile(
      name: 'Post',
      sceneFormat: 10,
      entities: [
        PrefabEntity(
          id: 'p0',
          name: 'Post',
          components: [_component('RigidBody3D')],
        ),
        PrefabEntity(
          id: 'l1',
          name: 'Lamp',
          parent: 'p0',
          prefab: PrefabInstance(
            path: 'assets/prefabs/lamp.prefab.json',
            overrides: [
              const PrefabOverride(
                target: 'b1',
                component: 'LightComponent',
                field: 'range',
                value: 9,
              ),
            ],
            removedComponents: {
              'b1': ['ShadowCaster2D'],
            },
          ),
        ),
      ],
    );
    final migrated = file.migrated(SceneFormat.migrate);
    expect(migrated.sceneFormat, SceneFormat.current);
    expect(
      migrated.entities.first.components.single['type'],
      'RigidBody3DComponent',
    );
    final instance = migrated.entities.last.prefab!;
    expect(instance.path, 'assets/prefabs/lamp.prefab.json');
    expect(instance.overrides.single.component, 'Light3DComponent');
    expect(instance.removedComponents, {
      'b1': ['ShadowCaster2DComponent'],
    });
  });
}
