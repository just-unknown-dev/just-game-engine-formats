// What an instance changes, worked back out from its entities: the round
// trip a saved scene makes.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

import 'prefab_fixtures.dart';

void main() {
  test('what an instance changed, worked back out: the round trip', () {
    final changed = PrefabInstance(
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
      ],
      removed: const ['c3/b1'],
      names: const {'b7': 'Bright bulb'},
      removedComponents: const {
        'a1': ['TransformComponent'],
      },
      addedComponents: {
        'b7': [
          {
            'type': 'TagComponent',
            'fields': {
              'tags': ['lit'],
            },
          },
        ],
      },
    );
    final made = PrefabExpander.expand(
      PrefabInstance(path: 'lamp.prefab.json'),
      resolve,
    )!;
    final current = PrefabExpander.expand(changed, resolve)!;
    final back = PrefabCollapse.diff('lamp.prefab.json', made, current);
    // The board was removed, so a change to it is gone with it.
    expect(back.removed, ['c3/b1']);
    expect(back.overrides.map((o) => '${o.target} ${o.field}'), ['b7 range']);
    expect(back.names, {'b7': 'Bright bulb'});
    expect(back.removedComponents, {
      'a1': ['TransformComponent'],
    });
    expect(back.addedComponents['b7']!.single['type'], 'TagComponent');
    // Made again from what was worked out: the same entities.
    final again = PrefabExpander.expand(back, resolve)!;
    expect(
      [for (final n in again) '${n.path} ${n.name} ${n.components}'],
      [for (final n in current) '${n.path} ${n.name} ${n.components}'],
    );
    expect(PrefabCollapse.diff('lamp.prefab.json', made, made).isPlain, isTrue);
  });

  test("a scene's marked records folded back into instances", () {
    final records = [
      {
        'name': 'Ground',
        'parentName': null,
        'components': [transform(0)],
      },
      {
        'name': 'Lamp 1',
        'parentName': 'Ground',
        'components': [transform(0)],
        'prefabRef': {
          'instance': 1,
          'path': 'a1',
          'block': {'path': 'lamp.prefab.json'},
        },
      },
      {
        'name': 'Bulb',
        'parentName': 'Lamp 1',
        'components': [transform(0), light(7)],
        'prefabRef': {'instance': 1, 'path': 'b7', 'parent': 'a1'},
      },
      {
        'name': 'Sign',
        'parentName': 'Lamp 1',
        'components': [transform(0)],
        'prefabRef': {'instance': 1, 'path': 'c3', 'parent': 'a1'},
      },
      {
        'name': 'Board',
        'parentName': 'Sign',
        'components': [transform(2)],
        'prefabRef': {'instance': 1, 'path': 'c3/b1', 'parent': 'c3'},
      },
      {
        'name': 'Moth',
        'parentName': 'Bulb',
        'components': [transform(0)],
        'parentInside': {'instance': 1, 'path': 'b7'},
      },
    ];
    final out = PrefabCollapse.collapseScene(records, resolve);
    expect(out.map((e) => e['name']), ['Ground', 'Lamp 1', 'Moth']);
    final block = PrefabInstance.fromJson(out[1]['prefab'] as Map);
    expect(block.overrides.map((o) => '${o.target}.${o.field}'), ['b7.range']);
    expect(out[1]['parentName'], 'Ground');
    expect([out[2]['parentName'], out[2]['parentTarget']], ['Lamp 1', 'b7']);
    expect(
      out.every(
        (e) => !e.containsKey('prefabRef') && !e.containsKey('parentInside'),
      ),
      isTrue,
    );
  });
}
