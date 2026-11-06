// Renamed components and fields, ready to apply: chains followed to the
// newest name, loops refused, keys renamed in place, and looking without
// writing.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/migration/component_renames.dart';
import 'package:test/test.dart';

void main() {
  test('a chain of renames ends at the newest name', () {
    final hooks = MigrationHooks()
      ..renamedTypes.addAll({
        'Coin': 'CollectibleComponent',
        'CollectibleComponent': 'Pickup2DComponent',
        'Same': 'Same',
      });
    final renames = ComponentRenames.of(hooks);
    expect(renames.types, {
      'Coin': 'Pickup2DComponent',
      'CollectibleComponent': 'Pickup2DComponent',
    });
    expect(renames.typeOf('Coin'), 'Pickup2DComponent');
    expect(renames.typeOf('Other'), 'Other');
  });

  test('renames that loop are a StateError naming the loop', () {
    final hooks = MigrationHooks()
      ..renamedTypes.addAll({'A': 'B', 'B': 'C', 'C': 'B'});
    expect(
      () => ComponentRenames.of(hooks),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          'The renamed '
              'component types loop: A → B → C → B. A rename must end at a '
              'name that is not renamed again.',
        ),
      ),
    );
    final fields = MigrationHooks()
      ..renamedFields['KitComponent'] = {'a': 'b', 'b': 'a'};
    expect(() => ComponentRenames.of(fields), throwsStateError);
  });

  test('fields are filed by the type renamed last, and chain too', () {
    final hooks = MigrationHooks()
      ..renamedTypes['Old'] = 'NewComponent'
      ..renamedFields['Old'] = {'speed': 'pace'}
      ..renamedFields['NewComponent'] = {'pace': 'velocity'};
    final renames = ComponentRenames.of(hooks);
    expect(renames.fields, {
      'NewComponent': {'speed': 'velocity', 'pace': 'velocity'},
    });
  });

  test("scene format 11's renames are the engine's with a package's on "
      'top', () {
    final hooks = MigrationHooks()
      ..renamedTypes['KitThing'] = 'KitThingComponent'
      ..renamedFields['Light2DComponent'] = {'radius': 'range'};
    final renames = ComponentRenames.formatEleven(hooks);
    expect(renames.types['Light2D'], 'Light2DComponent');
    expect(renames.types['KitThing'], 'KitThingComponent');
    expect(renames.fields['Light2DComponent'], {
      'colour': 'color',
      'castsShadows': 'castShadows',
      'radius': 'range',
    });
    expect(ComponentRenames.of(MigrationHooks.none).isEmpty, isTrue);
  });

  test('keys are renamed where they were; an old key beside its new name '
      'goes', () {
    final fields = <String, dynamic>{
      'colour': 1,
      'intensity': 2,
      'castsShadows': true,
    };
    ComponentRenames.renameKeys(fields, const {
      'colour': 'color',
      'castsShadows': 'castShadows',
    });
    expect(fields.keys, ['color', 'intensity', 'castShadows']);

    final both = <String, dynamic>{'colour': 1, 'radius': 3, 'color': 2};
    ComponentRenames.renameKeys(both, const {'colour': 'color'});
    expect(both, {'radius': 3, 'color': 2});
    expect(both.keys, ['radius', 'color']);
  });

  test('looking without writing changes nothing', () {
    final renames = ComponentRenames.of(
      MigrationHooks()
        ..renamedTypes['Old'] = 'NewComponent'
        ..renamedFields['NewComponent'] = {'a': 'b'},
    );
    final component = <String, dynamic>{
      'type': 'Old',
      'fields': <String, dynamic>{'a': 1},
    };
    expect(renames.renameComponent(component, write: false), isTrue);
    expect(component, {
      'type': 'Old',
      'fields': {'a': 1},
    });
    expect(renames.renameComponent(component, write: true), isTrue);
    expect(component, {
      'type': 'NewComponent',
      'fields': {'b': 1},
    });
    expect(renames.renameComponent(component, write: true), isFalse);

    final timeline = <String, dynamic>{
      'tracks': [
        {'kind': 'property', 'component': 'Old', 'field': 'a'},
        {'kind': 'event', 'events': <Object>[]},
      ],
    };
    expect(renames.renameTracks(timeline, write: false), isTrue);
    expect((timeline['tracks'] as List).first['component'], 'Old');
    renames.renameTracks(timeline, write: true);
    expect((timeline['tracks'] as List).first, {
      'kind': 'property',
      'component': 'NewComponent',
      'field': 'b',
    });
  });

  test("a prefab instance's changes, additions and removals", () {
    final renames = ComponentRenames.of(
      MigrationHooks()
        ..renamedTypes['Old'] = 'NewComponent'
        ..renamedFields['NewComponent'] = {'a': 'b'},
    );
    final block = <String, dynamic>{
      'path': 'p.prefab.json',
      'overrides': [
        {'target': 'x', 'component': 'Old', 'field': 'a', 'value': 1},
      ],
      'addedComponents': [
        {
          'target': 'x',
          'component': {
            'type': 'Old',
            'fields': {'a': 2},
          },
        },
      ],
      'removedComponents': [
        {
          'target': 'y',
          'types': ['Old', 'Kept'],
        },
      ],
    };
    expect(renames.renameInPrefab(block, write: true), isTrue);
    expect(block['overrides'], [
      {'target': 'x', 'component': 'NewComponent', 'field': 'b', 'value': 1},
    ]);
    expect((block['addedComponents'] as List).single['component'], {
      'type': 'NewComponent',
      'fields': {'b': 2},
    });
    expect((block['removedComponents'] as List).single['types'], [
      'NewComponent',
      'Kept',
    ]);
    expect(renames.renameInPrefab(block, write: false), isFalse);
  });
}
