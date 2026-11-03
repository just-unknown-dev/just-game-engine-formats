// Prefab files: read and written, checked; made into entities with
// nested prefabs and an instance's changes, addressed by paths of ids; and
// what an instance changes worked back out from its entities — the round
// trip a saved scene makes. Scenes at v10 hold instances; v9 ones load as
// they were.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

Map<String, dynamic> _transform(double x) => {
  'type': 'TransformComponent',
  'fields': {
    'position': {'x': x, 'y': 0, 'z': 0},
  },
};

Map<String, dynamic> _light(double range) => {
  'type': 'Light3DComponent',
  'fields': {'range': range},
};

/// A sign: a post with a board on it.
final _sign = PrefabFile(
  name: 'Sign',
  entities: [
    PrefabEntity(id: 'p0', name: 'Post', components: [_transform(0)]),
    PrefabEntity(
      id: 'b1',
      name: 'Board',
      parent: 'p0',
      components: [_transform(0.5)],
    ),
  ],
);

/// A lamp: a pole, a bulb under it, and a sign nested on it.
final _lamp = PrefabFile(
  name: 'Lamp',
  entities: [
    PrefabEntity(id: 'a1', name: 'Pole', components: [_transform(0)]),
    PrefabEntity(
      id: 'b7',
      name: 'Bulb',
      parent: 'a1',
      components: [_transform(0), _light(5)],
    ),
    PrefabEntity(
      id: 'c3',
      name: 'Sign',
      parent: 'a1',
      prefab: PrefabInstance(
        path: 'sign.prefab.json',
        overrides: const [
          PrefabOverride(
            target: 'b1',
            component: 'TransformComponent',
            field: 'position',
            value: {'x': 2, 'y': 0, 'z': 0},
          ),
        ],
      ),
    ),
  ],
);

PrefabFile? _resolve(String path) => switch (path) {
  'sign.prefab.json' => _sign,
  'lamp.prefab.json' => _lamp,
  _ => null,
};

void main() {
  group('the file', () {
    test('written and read back the same', () {
      final back = PrefabFile.parse(_lamp.encode());
      expect(back.toJson(), _lamp.toJson());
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
  });

  group('made into entities', () {
    test(
      'nested prefabs inside, by paths of ids; the nested one\'s changes kept',
      () {
        final nodes = PrefabExpander.expand(
          PrefabInstance(path: 'lamp.prefab.json'),
          _resolve,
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
            PrefabInstance.addedKey('a1', 'TagComponent'): {
              'type': 'TagComponent',
              'fields': {
                'tags': ['lamp'],
              },
            },
          },
        ),
        _resolve,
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
        _resolve,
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
          PrefabExpander.expand(PrefabInstance(path: 'nowhere'), _resolve),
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
          () =>
              PrefabExpander.expand(PrefabInstance(path: 'loop'), (_) => loop),
          throwsFormatException,
        );
      },
    );

    test('a scene\'s instances become entries: by index inside, refs kept', () {
      final entries = PrefabExpander.expandScene([
        {
          'name': 'Ground',
          'components': [_transform(0)],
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
      ], _resolve);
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
      expect(
        (entries[5]['prefabRef'] as Map)['missing'],
        'nowhere.prefab.json',
      );
      expect(PrefabExpander.pathsIn(entries.take(1)), isEmpty);
    });
  });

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
        PrefabInstance.addedKey('b7', 'TagComponent'): {
          'type': 'TagComponent',
          'fields': {
            'tags': ['lit'],
          },
        },
      },
    );
    final made = PrefabExpander.expand(
      PrefabInstance(path: 'lamp.prefab.json'),
      _resolve,
    )!;
    final current = PrefabExpander.expand(changed, _resolve)!;
    final back = PrefabCollapse.diff('lamp.prefab.json', made, current);
    // The board was removed, so a change to it is gone with it.
    expect(back.removed, ['c3/b1']);
    expect(back.overrides.map((o) => '${o.target} ${o.field}'), ['b7 range']);
    expect(back.names, {'b7': 'Bright bulb'});
    expect(back.removedComponents, {
      'a1': ['TransformComponent'],
    });
    expect(back.added('b7').single['type'], 'TagComponent');
    // Made again from what was worked out: the same entities.
    final again = PrefabExpander.expand(back, _resolve)!;
    expect(
      [for (final n in again) '${n.path} ${n.name} ${n.components}'],
      [for (final n in current) '${n.path} ${n.name} ${n.components}'],
    );
    expect(PrefabCollapse.diff('lamp.prefab.json', made, made).isPlain, isTrue);
  });

  group('applied to the prefab', () {
    test(
      'fields into its entities; inside a nested one, into that instance',
      () {
        final next = PrefabApply.apply(
          _lamp,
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
              components: [_transform(1)],
            ),
          ],
          resolve: _resolve,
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
      },
    );

    test('removed: with what is under it', () {
      final next = PrefabApply.apply(
        _lamp,
        PrefabInstance(
          path: 'lamp.prefab.json',
          removed: const ['b7', 'c3/b1'],
        ),
        resolve: _resolve,
      );
      expect(next.entities.map((e) => e.id), ['a1', 'c3']);
      expect(next.byId('c3')!.prefab!.removed, ['b1']);
      expect(PrefabApply.newId(next, {'e1'}), isNot(anyOf('e1', 'a1', 'c3')));
    });
  });

  test("a scene's marked records folded back into instances", () {
    final records = [
      {
        'name': 'Ground',
        'parentName': null,
        'components': [_transform(0)],
      },
      {
        'name': 'Lamp 1',
        'parentName': 'Ground',
        'components': [_transform(0)],
        'prefabRef': {
          'instance': 1,
          'path': 'a1',
          'block': {'path': 'lamp.prefab.json'},
        },
      },
      {
        'name': 'Bulb',
        'parentName': 'Lamp 1',
        'components': [_transform(0), _light(7)],
        'prefabRef': {'instance': 1, 'path': 'b7', 'parent': 'a1'},
      },
      {
        'name': 'Sign',
        'parentName': 'Lamp 1',
        'components': [_transform(0)],
        'prefabRef': {'instance': 1, 'path': 'c3', 'parent': 'a1'},
      },
      {
        'name': 'Board',
        'parentName': 'Sign',
        'components': [_transform(2)],
        'prefabRef': {'instance': 1, 'path': 'c3/b1', 'parent': 'c3'},
      },
      {
        'name': 'Moth',
        'parentName': 'Bulb',
        'components': [_transform(0)],
        'parentInside': {'instance': 1, 'path': 'b7'},
      },
    ];
    final out = PrefabExpander.collapseScene(records, _resolve);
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

  test('scenes are at v11; a v9 one migrates as it was', () {
    expect(SceneFormat.current, 11);
    final migrated = SceneFormat.migrate({
      'version': 9,
      'entities': [
        {
          'name': 'A',
          'components': [_transform(1)],
        },
      ],
    });
    expect(migrated['version'], 11);
    expect((migrated['entities'] as List).single['components'], [
      _transform(1),
    ]);
  });
}
