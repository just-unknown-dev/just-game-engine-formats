// v9 → v10: a scene may place prefabs. A v9 scene has none, so nothing is
// rewritten; a package's rules for v9 still run.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('nothing is rewritten, and the packages\' v9 rules run', () {
    final transform = {
      'type': 'TransformComponent',
      'fields': {
        'position': {'x': 1, 'y': 0, 'z': 0},
      },
    };
    final seen = <String>[];
    final hooks = MigrationHooks();
    hooks.perType(9)['TransformComponent'] = (fields) => seen.add('type');
    hooks.perEntity(9).add((entity, scene) => seen.add('${entity['name']}'));
    final out = SceneFormat.migrate({
      'version': 9,
      'entities': [
        {
          'name': 'A',
          'components': [transform],
        },
      ],
    }, hooks: hooks);
    expect(seen, ['type', 'A']);
    expect(out['version'], SceneFormat.current);
    expect((out['entities'] as List).single['components'], [transform]);
  });
}
