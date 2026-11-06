// scenes.json: the scene list `just game scene` and the editor both read and
// write.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('reads the list, skipping what is not a name', () {
    expect(SceneManifest.parse('{"scenes": ["a", 3, "b"]}'), ['a', 'b']);
  });

  test('a broken or odd file lists nothing', () {
    expect(SceneManifest.parse('not json'), isEmpty);
    expect(SceneManifest.parse('[1, 2]'), isEmpty);
    expect(SceneManifest.parse('{"scenes": "a"}'), isEmpty);
  });

  test('writes what the editor writes', () {
    expect(
      SceneManifest.encode(['level_01', 'level_02']),
      '{\n  "scenes": [\n    "level_01",\n    "level_02"\n  ]\n}',
    );
    expect(SceneManifest.scenePath('cave'), 'assets/scenes/cave.scene.json');
  });
}
