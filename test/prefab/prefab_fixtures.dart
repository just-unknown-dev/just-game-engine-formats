// Two prefabs the prefab tests share: a sign, and a lamp with a sign
// nested on it.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';

/// A transform at [x].
Map<String, dynamic> transform(double x) => {
  'type': 'TransformComponent',
  'fields': {
    'position': {'x': x, 'y': 0, 'z': 0},
  },
};

/// A 3-D light reaching [range].
Map<String, dynamic> light(double range) => {
  'type': 'Light3DComponent',
  'fields': {'range': range},
};

/// A sign: a post with a board on it.
final sign = PrefabFile(
  name: 'Sign',
  entities: [
    PrefabEntity(id: 'p0', name: 'Post', components: [transform(0)]),
    PrefabEntity(
      id: 'b1',
      name: 'Board',
      parent: 'p0',
      components: [transform(0.5)],
    ),
  ],
);

/// A lamp: a pole, a bulb under it, and a sign nested on it.
final lamp = PrefabFile(
  name: 'Lamp',
  entities: [
    PrefabEntity(id: 'a1', name: 'Pole', components: [transform(0)]),
    PrefabEntity(
      id: 'b7',
      name: 'Bulb',
      parent: 'a1',
      components: [transform(0), light(5)],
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

/// Reads the two prefabs above by path.
PrefabFile? resolve(String path) => switch (path) {
  'sign.prefab.json' => sign,
  'lamp.prefab.json' => lamp,
  _ => null,
};
