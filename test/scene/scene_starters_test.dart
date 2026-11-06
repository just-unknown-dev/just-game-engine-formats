// The scenes a new level starts from, as `just game scene new` and the
// editor's New Scene both write them.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('a 2-D starter is current and has the three entities', () {
    final scene = SceneStarters.twoD('level_01');
    expect(scene['version'], SceneFormat.current);
    expect(scene['mode'], '2d');
    expect(
      [for (final e in scene['entities'] as List) (e as Map)['name']],
      ['MainCamera', 'LevelBounds', 'PlayerSpawn'],
    );
  });

  test('a 3-D starter has a perspective camera and a spawn', () {
    final scene = SceneStarters.forMode('world', mode: '3d');
    expect(scene['mode'], '3d');
    expect(SceneStarters.encode(scene), contains('"perspective"'));
    expect(() => SceneStarters.forMode('x', mode: '4d'), throwsArgumentError);
  });

  test('a starter needs no migration', () {
    final scene = SceneStarters.twoD('level_01');
    expect(identical(SceneFormat.migrate(scene), scene), isTrue);
  });
}
