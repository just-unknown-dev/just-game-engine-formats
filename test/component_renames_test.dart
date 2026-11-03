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
