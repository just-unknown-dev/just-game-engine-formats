// An editor's Apply: what an instance changes, written into its prefab.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

import 'prefab_fixtures.dart';

void main() {
  test('fields into its entities; inside a nested one, into that instance', () {
    final next = PrefabApply.apply(
      lamp,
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
            value: {'x': 4, 'y': 0, 'z': 0},
          ),
        ],
        names: const {'b7': 'Bright bulb', 'c3': 'Big sign'},
      ),
      added: [
        PrefabEntity(
          id: 'new1',
          name: 'Moth',
          parent: 'b7',
          components: [transform(1)],
        ),
      ],
      resolve: resolve,
    );
    expect((next.byId('b7')!.components.last['fields'] as Map)['range'], 9);
    expect(next.byId('b7')!.name, 'Bright bulb');
    expect(
      next.byId('c3')!.name,
      'Big sign',
      reason: "the nested one's top is the outer entity",
    );
    final nested = next.byId('c3')!.prefab!;
    expect(nested.overrides.single.value, {
      'x': 4,
      'y': 0,
      'z': 0,
    }, reason: 'replacing what it had there');
    expect(next.entities.last.name, 'Moth');
    expect(next.validate(), isEmpty);
  });

  test('removed: with what is under it', () {
    final next = PrefabApply.apply(
      lamp,
      PrefabInstance(path: 'lamp.prefab.json', removed: const ['b7', 'c3/b1']),
      resolve: resolve,
    );
    expect(next.entities.map((e) => e.id), ['a1', 'c3']);
    expect(next.byId('c3')!.prefab!.removed, ['b1']);
    expect(PrefabApply.newId(next, {'e1'}), isNot(anyOf('e1', 'a1', 'c3')));
  });

  test('removing a nested instance removes the entity, not its top', () {
    final made = PrefabExpander.expand(
      PrefabInstance(path: 'lamp.prefab.json'),
      resolve,
    )!;
    final current = [
      for (final n in made)
        if (!n.path.startsWith('c3')) n,
    ];
    final diff = PrefabCollapse.diff('lamp.prefab.json', made, current);
    expect(diff.removed, ['c3']);

    final next = PrefabApply.apply(lamp, diff, resolve: resolve);
    expect(next.entities.map((e) => e.id), ['a1', 'b7']);
    final again = PrefabExpander.expand(
      PrefabInstance(path: 'lamp.prefab.json'),
      (p) => p == 'lamp.prefab.json' ? next : resolve(p),
    )!;
    expect(again.map((n) => n.path), ['a1', 'b7']);
  });

  test('an added component goes on the entity, or into a nested instance by '
      'its target, replacing one of its type', () {
    Map<String, dynamic> tag(String name) => {
      'type': 'TagComponent',
      'fields': {
        'tags': [name],
      },
    };
    final next = PrefabApply.apply(
      lamp,
      PrefabInstance(
        path: 'lamp.prefab.json',
        addedComponents: {
          'c3/b1': [tag('board')],
          'b7': [tag('bulb')],
        },
      ),
      resolve: resolve,
    );
    expect(next.byId('c3')!.prefab!.addedComponents, {
      'b1': [tag('board')],
    });
    expect(next.byId('b7')!.components.last, tag('bulb'));
    final again = PrefabApply.apply(
      next,
      PrefabInstance(
        path: 'lamp.prefab.json',
        addedComponents: {
          'c3/b1': [tag('sign')],
        },
      ),
      resolve: resolve,
    );
    expect(again.byId('c3')!.prefab!.addedComponents, {
      'b1': [tag('sign')],
    });
  });
}
