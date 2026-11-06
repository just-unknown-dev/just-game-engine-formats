// What a prefab instance changes, as its block saves it: read, written and
// compared; added components filed by the entity they go on.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

Map<String, dynamic> _component(String type, [Object? value]) => {
  'type': type,
  'fields': {'value': ?value},
};

void main() {
  test('added components are filed by target, and written back in order', () {
    final block = {
      'path': 'p.prefab.json',
      'addedComponents': [
        {'target': 'a', 'component': _component('X')},
        {'target': 'b', 'component': _component('Y')},
        {'target': 'a', 'component': _component('Z')},
      ],
    };
    final instance = PrefabInstance.fromJson(block);
    expect(instance.addedComponents.keys, ['a', 'b']);
    expect(instance.addedComponents['a']!.map((c) => c['type']), ['X', 'Z']);
    expect(
      [
        for (final a in instance.toJson()['addedComponents'] as List)
          '${a['target']} ${(a['component'] as Map)['type']}',
      ],
      ['a X', 'a Z', 'b Y'],
    );
    expect(PrefabInstance.fromJson(instance.toJson()), instance);
  });

  test('one built in code writes its JSON; a target given nothing is left '
      'out', () {
    // Built from a map keyed by anything but `target|type`, the old block
    // threw a RangeError here.
    final instance = PrefabInstance(
      path: 'p.prefab.json',
      addedComponents: {
        'b7': [_component('TagComponent')],
        'c1': [],
      },
    );
    expect(instance.toJson(), {
      'path': 'p.prefab.json',
      'addedComponents': [
        {
          'target': 'b7',
          'component': {'type': 'TagComponent', 'fields': <String, dynamic>{}},
        },
      ],
    });
    expect(instance.addedComponents.keys, ['b7']);
    expect(
      PrefabInstance(path: 'p', addedComponents: const {'x': []}).isPlain,
      isTrue,
    );
    expect(
      () => instance.addedComponents['b7']!.add(_component('More')),
      throwsUnsupportedError,
    );
  });

  test('a component added twice to one target is read once: the later, '
      'where the first was', () {
    final instance = PrefabInstance.fromJson({
      'path': 'p.prefab.json',
      'addedComponents': [
        {'target': 'a', 'component': _component('X', 1)},
        {'target': 'a', 'component': _component('Y')},
        {'target': 'a', 'component': _component('X', 2)},
      ],
    });
    expect(instance.addedComponents['a'], [
      _component('X', 2),
      _component('Y'),
    ]);
  });

  test('a block that is broken is a FormatException', () {
    for (final block in <Map>[
      {'overrides': <Object>[]},
      {
        'path': 'p.prefab.json',
        'addedComponents': [
          {
            'target': 'a',
            'component': {'fields': <String, dynamic>{}},
          },
        ],
      },
      {
        'path': 'p.prefab.json',
        'addedComponents': [
          {'target': 3, 'component': _component('X')},
        ],
      },
      {
        'path': 'p.prefab.json',
        'names': {'a': 4},
      },
    ]) {
      expect(
        () => PrefabInstance.fromJson(block),
        throwsFormatException,
        reason: '$block',
      );
    }
  });

  test('every change round-trips', () {
    final instance = PrefabInstance(
      path: 'p.prefab.json',
      overrides: const [
        PrefabOverride(
          target: 'c3/x9',
          component: 'Light3DComponent',
          field: 'range',
          value: {'deep': 1},
        ),
      ],
      removed: const ['d4'],
      addedComponents: {
        'a1': [_component('TagComponent')],
      },
      removedComponents: const {
        'a1': ['TransformComponent'],
      },
      names: const {'b7': 'Bright'},
      enabled: const {'b7': false},
    );
    final again = PrefabInstance.fromJson(instance.toJson());
    expect(again, instance);
    expect(again.hashCode, instance.hashCode);
    expect(again.isPlain, isFalse);
    expect(PrefabInstance(path: 'p').isPlain, isTrue);
  });
}
