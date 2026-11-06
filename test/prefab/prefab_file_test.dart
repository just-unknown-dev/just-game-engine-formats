// Prefab files: read and written, checked, refused when newer, and brought
// up to date as a scene is.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

import 'prefab_fixtures.dart';

void main() {
  test('written and read back the same', () {
    final back = PrefabFile.parse(lamp.encode());
    expect(back.toJson(), lamp.toJson());
    expect(back.root.id, 'a1');
    expect(back.byId('c3')!.prefab!.path, 'sign.prefab.json');
    expect(back.sceneFormat, SceneFormat.current);
  });

  test('one entity at the top, ids unique, parents before children', () {
    final bad = PrefabFile(
      name: 'Bad',
      entities: [
        PrefabEntity(id: 'a', name: 'A'),
        PrefabEntity(id: 'a', name: 'B', parent: 'z'),
        PrefabEntity(id: 'x/y', name: 'C'),
      ],
    );
    final problems = bad.validate();
    expect(problems, contains(contains('2 entities at the top')));
    expect(problems, contains(contains('Two entities have the id "a"')));
    expect(problems, contains(contains('not in it')));
    expect(problems, contains(contains('is not an id')));
    expect(() => PrefabFile.fromJson(bad.toJson()), throwsFormatException);
    expect(
      () => PrefabFile.parse('{"formatVersion": 2, "entities": []}'),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
  });

  test("a v10 prefab file renames its components and its instances' "
      'changes', () {
    final file = PrefabFile(
      name: 'Post',
      sceneFormat: 10,
      entities: [
        PrefabEntity(
          id: 'p0',
          name: 'Post',
          components: [
            {'type': 'RigidBody3D', 'fields': <String, dynamic>{}},
          ],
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

  test('a prefab whose components are in a newer scene format is refused', () {
    final newer = {...lamp.toJson(), 'sceneFormat': SceneFormat.current + 1};
    expect(
      () => PrefabFile.fromJson(newer),
      throwsA(
        isA<UnsupportedFormatVersionException>()
            .having((e) => e.found, 'found', SceneFormat.current + 1)
            .having((e) => e.supported, 'supported', SceneFormat.current),
      ),
    );
    for (final bad in <Object>[-3.7, 2.5, '11', -1]) {
      expect(
        () => PrefabFile.fromJson({...lamp.toJson(), 'sceneFormat': bad}),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('"sceneFormat"'),
          ),
        ),
        reason: '$bad',
      );
    }
    expect(
      PrefabFile.fromJson({...lamp.toJson(), 'sceneFormat': 10}).sceneFormat,
      10,
    );
    expect(
      PrefabFile.fromJson(
        {...lamp.toJson()}..remove('sceneFormat'),
      ).sceneFormat,
      SceneFormat.current,
    );
  });

  test("a current prefab takes a package's renames; one naming none is "
      'itself', () {
    final hooks = MigrationHooks()
      ..renamedTypes['CollectibleComponent'] = 'Pickup2DComponent'
      ..renamedFields['Pickup2DComponent'] = {'value': 'points'};
    Map<String, dynamic> migrate(Map<String, dynamic> scene) =>
        SceneFormat.migrate(scene, hooks: hooks);

    final coin = PrefabFile(
      name: 'Coin',
      entities: [
        PrefabEntity(
          id: 'c0',
          name: 'Coin',
          components: [
            transform(0),
            {
              'type': 'CollectibleComponent',
              'fields': {'value': 10},
            },
          ],
        ),
        PrefabEntity(
          id: 'n1',
          name: 'Chest',
          parent: 'c0',
          prefab: PrefabInstance(
            path: 'chest.prefab.json',
            overrides: const [
              PrefabOverride(
                target: 'k1',
                component: 'CollectibleComponent',
                field: 'value',
                value: 3,
              ),
            ],
          ),
        ),
      ],
    );
    final migrated = coin.migrated(migrate);
    expect(migrated.sceneFormat, SceneFormat.current);
    expect(migrated.entities.first.components.last, {
      'type': 'Pickup2DComponent',
      'fields': {'points': 10},
    });
    final override = migrated.entities.last.prefab!.overrides.single;
    expect(
      [override.component, override.field],
      ['Pickup2DComponent', 'points'],
    );
    expect(identical(migrated.migrated(migrate), migrated), isTrue);
    expect(identical(lamp.migrated(migrate), lamp), isTrue);
  });
}
