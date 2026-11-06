// Prefab instances made into entities: nested prefabs, addressed by paths
// of ids, and an instance's changes; a scene's instances as entries.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

import 'prefab_fixtures.dart';

void main() {
  test(
    'nested prefabs inside, by paths of ids; the nested one\'s changes kept',
    () {
      final nodes = PrefabExpander.expand(
        PrefabInstance(path: 'lamp.prefab.json'),
        resolve,
      )!;
      expect(nodes.map((n) => n.path), ['a1', 'b7', 'c3', 'c3/b1']);
      expect(nodes.map((n) => n.parent), [null, 'a1', 'a1', 'c3']);
      expect(
        nodes[2].name,
        'Sign',
        reason: 'the nested top takes the outer entity\'s name',
      );
      final board = nodes[3].componentOf('TransformComponent')!;
      expect((board['fields'] as Map)['position'], {'x': 2, 'y': 0, 'z': 0});
    },
  );

  test('an instance\'s changes reach into what is nested', () {
    final nodes = PrefabExpander.expand(
      PrefabInstance(
        path: 'lamp.prefab.json',
        overrides: const [
          PrefabOverride(
            target: 'b7',
            component: 'Light3DComponent',
            field: 'range',
            value: 9,
          ),
          PrefabOverride(
            target: 'c3/b1',
            component: 'TransformComponent',
            field: 'position',
            value: {'x': 3, 'y': 0, 'z': 0},
          ),
          PrefabOverride(
            target: 'gone',
            component: 'Light3DComponent',
            field: 'range',
            value: 1,
          ),
        ],
        names: const {'b7': 'Bright bulb'},
        enabled: const {'c3': false},
        removedComponents: const {
          'a1': ['TransformComponent'],
        },
        addedComponents: {
          'a1': [
            {
              'type': 'TagComponent',
              'fields': {
                'tags': ['lamp'],
              },
            },
          ],
        },
      ),
      resolve,
    )!;
    final byPath = {for (final n in nodes) n.path: n};
    expect(
      (byPath['b7']!.componentOf('Light3DComponent')!['fields']
          as Map)['range'],
      9,
    );
    expect(
      ((byPath['c3/b1']!.componentOf('TransformComponent')!['fields']
              as Map)['position']
          as Map)['x'],
      3,
    );
    expect(byPath['b7']!.name, 'Bright bulb');
    expect(byPath['c3']!.enabled, isFalse);
    expect(byPath['a1']!.components.map((c) => c['type']), ['TagComponent']);
  });

  test('removing an entity removes what is under it', () {
    final nodes = PrefabExpander.expand(
      PrefabInstance(path: 'lamp.prefab.json', removed: const ['c3']),
      resolve,
    )!;
    expect(nodes.map((n) => n.path), ['a1', 'b7']);
  });

  test(
    'a missing nested prefab stands empty; one holding itself is refused',
    () {
      final broken = PrefabFile(
        name: 'Broken',
        entities: [
          PrefabEntity(id: 'r', name: 'R'),
          PrefabEntity(
            id: 'n',
            name: 'N',
            parent: 'r',
            prefab: PrefabInstance(path: 'nowhere.prefab.json'),
          ),
        ],
      );
      final nodes = PrefabExpander.expand(
        PrefabInstance(path: 'broken'),
        (p) => p == 'broken' ? broken : null,
      )!;
      expect(nodes.last.missing, 'nowhere.prefab.json');
      expect(
        PrefabExpander.expand(PrefabInstance(path: 'nowhere'), resolve),
        isNull,
      );

      final loop = PrefabFile(
        name: 'Loop',
        entities: [
          PrefabEntity(id: 'r', name: 'R'),
          PrefabEntity(
            id: 'n',
            name: 'N',
            parent: 'r',
            prefab: PrefabInstance(path: 'loop'),
          ),
        ],
      );
      expect(
        () => PrefabExpander.expand(PrefabInstance(path: 'loop'), (_) => loop),
        throwsFormatException,
      );
    },
  );

  test('a scene\'s instances become entries: by index inside, refs kept', () {
    final entries = PrefabExpander.expandScene([
      {
        'name': 'Ground',
        'components': [transform(0)],
      },
      {
        'name': 'Lamp 1',
        'parentName': 'Ground',
        'prefab': {'path': 'lamp.prefab.json'},
      },
      {
        'name': 'Missing',
        'prefab': {'path': 'nowhere.prefab.json'},
      },
    ], resolve);
    expect(entries.map((e) => e['name']), [
      'Ground',
      'Lamp 1',
      'Bulb',
      'Sign',
      'Board',
      'Missing',
    ]);
    expect(entries[1]['parentName'], 'Ground');
    expect(entries[2]['parentIndex'], 1);
    expect(entries[4]['parentIndex'], 3);
    expect((entries[4]['prefabRef'] as Map)['path'], 'c3/b1');
    expect((entries[1]['prefabRef'] as Map)['block'], {
      'path': 'lamp.prefab.json',
    });
    expect((entries[5]['prefabRef'] as Map)['missing'], 'nowhere.prefab.json');
    expect(PrefabExpander.pathsIn(entries.take(1)), isEmpty);
  });

  test('a nested instance that removes its own top makes nothing', () {
    // What Apply wrote before 0.3.0 when a nested instance was deleted:
    // it loads, with the instance and what is under it gone.
    final written = PrefabFile(
      name: 'Lamp',
      entities: [
        PrefabEntity(id: 'a1', name: 'Pole', components: [transform(0)]),
        PrefabEntity(
          id: 'c3',
          name: 'Sign',
          parent: 'a1',
          prefab: PrefabInstance(
            path: 'sign.prefab.json',
            removed: const ['p0'],
          ),
        ),
        PrefabEntity(
          id: 'k9',
          name: 'Under the sign',
          parent: 'c3',
          components: [transform(1)],
        ),
      ],
    );
    final nodes = PrefabExpander.expand(
      PrefabInstance(path: 'written.prefab.json'),
      (p) => p == 'written.prefab.json' ? written : resolve(p),
    )!;
    expect(nodes.map((n) => n.path), ['a1']);
  });

  test('a scene placing one prefab many times gives each instance copies '
      'of its own', () {
    final entries = PrefabExpander.expandScene([
      {
        'name': 'Lamp 1',
        'prefab': {'path': 'lamp.prefab.json'},
      },
      {
        'name': 'Lamp 2',
        'prefab': {
          'path': 'lamp.prefab.json',
          'overrides': [
            {
              'target': 'b7',
              'component': 'Light3DComponent',
              'field': 'range',
              'value': 9,
            },
          ],
        },
      },
    ], resolve);
    expect(entries.map((e) => e['name']), [
      'Lamp 1',
      'Bulb',
      'Sign',
      'Board',
      'Lamp 2',
      'Bulb',
      'Sign',
      'Board',
    ]);
    Map range(Map entry) => (entry['components'] as List).last['fields'] as Map;
    expect(range(entries[1])['range'], 5);
    expect(range(entries[5])['range'], 9);
    range(entries[1])['range'] = 1;
    expect(range(entries[5])['range'], 9, reason: 'nothing shared');
    final home1 = (entries[0]['prefabRef'] as Map)['home'] as Map;
    final home2 = (entries[4]['prefabRef'] as Map)['home'] as Map;
    expect(home1, home2);
    expect(identical(home1, home2), isFalse);
    // The prefab itself is untouched.
    final again = PrefabExpander.expand(
      PrefabInstance(path: 'lamp.prefab.json'),
      resolve,
    )!;
    expect(
      (again[1].componentOf('Light3DComponent')!['fields'] as Map)['range'],
      5,
    );
  });

  test('a node copied is changed apart from the one it was copied from', () {
    final node = PrefabNode(
      path: 'a1',
      name: 'Pole',
      components: [transform(0)],
    );
    final copy = node.copy()..name = 'Other';
    (copy.components.single['fields'] as Map)['position'] = 'moved';
    expect(node.name, 'Pole');
    expect(node.components.single, transform(0));
  });
}
