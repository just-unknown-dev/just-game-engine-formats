// tags.json and physics.json, read as the engine reads them.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  group('TagsFile', () {
    test('reads every form the engine reads', () {
      final tags = TagsFile.parse({
        'version': 1,
        'tags': [
          {'name': ' player ', 'color': 0xFF4FC3F7, 'description': 'Us'},
          'enemy',
          {'name': ''},
        ],
      });
      expect(tags.map((t) => t.name), ['player', 'enemy']);
      expect(tags.first.color, 0xFF4FC3F7);
      expect(TagsFile.parse(['coin']).single.name, 'coin');
      expect(TagsFile.parse(null), isEmpty);
    });

    test('refuses a newer file, and says what it would skip', () {
      expect(
        () => TagsFile.parse({'version': 2, 'tags': <Object>[]}),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      expect(TagsFile.problems(['a', 'a', '']), [
        '"a" is listed twice.',
        'tags[2] has no name, so it is skipped.',
      ]);
    });
  });

  group('PhysicsLayersFile', () {
    test('reads layers, their names and what they ignore', () {
      final layers = PhysicsLayersFile.parse({
        'version': 1,
        'layers': [
          {'index': 0, 'name': 'Default'},
          {
            'index': 3,
            'name': 'Ghosts',
            'ignores': [0, 3, 99],
          },
          {'index': 20, 'name': 'Out of range'},
        ],
      });
      expect(layers.map((l) => l.index), [0, 3]);
      expect(layers.last.ignores, [0, 3]);
    });

    test('says what is wrong', () {
      expect(PhysicsLayersFile.problems('nope'), ['It is not a JSON object.']);
      final problems = PhysicsLayersFile.problems({
        'layers': [
          {'index': 1, 'name': 'Walls'},
          {'index': 1, 'name': 'walls'},
          {'index': 2, 'name': 'x' * 30},
          {'name': 'no index'},
        ],
      });
      expect(problems, contains('Layer 1 is listed twice.'));
      expect(problems, contains('Two layers are called "walls".'));
      expect(problems.any((p) => p.contains('longer than 24')), isTrue);
      expect(problems.any((p) => p.contains('no index')), isTrue);
    });
  });
}
