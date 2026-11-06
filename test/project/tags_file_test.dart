// tags.json: read in every form a project has, refused when newer, written
// as the engine writes it.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('reads every form, skipping a nameless tag and a name listed again', () {
    final tags = TagsFile.read({
      'version': 1,
      'tags': [
        {'name': ' player ', 'color': 0xFF4FC3F7, 'description': 'Us'},
        'enemy',
        {'name': ''},
        'player',
        {'name': 'coin', 'color': 'red', 'description': 3},
      ],
    });
    expect(tags.map((t) => t.name), ['player', 'enemy', 'coin']);
    expect(tags.first.color, 0xFF4FC3F7);
    expect(tags.first.description, 'Us');
    expect([tags.last.color, tags.last.description], [null, '']);
    expect(TagsFile.read(['coin']).single.name, 'coin');
    expect(TagsFile.read(null), isEmpty);
    expect(TagsFile.read({'tags': 'none'}), isEmpty);
  });

  test('refuses a newer file, and says what it would skip', () {
    expect(
      () => TagsFile.read({'version': 2, 'tags': <Object>[]}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
    expect(TagsFile.problems(['a', 'a', '']), [
      '"a" is listed twice.',
      'tags[2] has no name, so it is skipped.',
    ]);
    expect(TagsFile.problems({'tags': 'x'}), ['"tags" is not a list.']);
  });

  test('written as the engine writes it, and read back the same', () {
    const tags = [
      TagEntry('player', color: 0xFF4FC3F7, description: 'Us'),
      TagEntry('enemy'),
    ];
    final json = TagsFile.toJson(tags);
    expect(json, {
      'version': 1,
      'tags': [
        {'name': 'player', 'color': 0xFF4FC3F7, 'description': 'Us'},
        {'name': 'enemy'},
      ],
    });
    expect(
      [for (final t in TagsFile.read(json)) t.toJson()],
      [for (final t in tags) t.toJson()],
    );
  });
}
