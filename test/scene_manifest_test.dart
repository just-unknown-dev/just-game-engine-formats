// scenes.json, the naming rules and the starters, as `just game scene` and the
// editor's New Scene both use them.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  group('SceneManifest', () {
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
  });

  group('SceneNames', () {
    test('takes an identifier that is free', () {
      expect(SceneNames.problem('level_04', existing: ['level_03']), isNull);
      expect(SceneNames.problem('_hidden'), isNull);
    });

    test('refuses an empty name, a bad shape and a keyword', () {
      expect(SceneNames.problem(''), contains('empty'));
      expect(SceneNames.problem('1st'), contains('letter or underscore'));
      expect(SceneNames.problem('my level'), contains('letter or underscore'));
      expect(SceneNames.problem('class'), contains('keyword'));
    });

    test('refuses a name taken in another case', () {
      expect(
        SceneNames.problem('Cave', existing: ['cave']),
        'A scene named "Cave" already exists.',
      );
    });

    test('suggests the next name', () {
      expect(SceneNames.suggest([]), 'level_01');
      expect(SceneNames.suggest(['level_01', 'level_02']), 'level_03');
      expect(SceneNames.suggest(['cave']), 'cave_2');
      expect(SceneNames.suggest(['level_09']), 'level_10');
      expect(SceneNames.suggest(['a', 'level_03'], after: 'a'), 'a_2');
    });

    test('treats a number too long to count on as part of the name', () {
      final long = 'a${'9' * 20}';
      expect(SceneNames.suggest([long]), '${long}_2');
      expect(SceneNames.suggest(['b${'9' * 15}']), 'b1${'0' * 15}');
    });
  });

  group('SceneStarters', () {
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
  });
}
