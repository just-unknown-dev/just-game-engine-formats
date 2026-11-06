// physics.json: the named layers and which of them collide, read, checked
// and written as the engine writes it.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('reads layers, their names and what they ignore', () {
    final layers = PhysicsLayersFile.read({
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
    expect(
      () => PhysicsLayersFile.read({'version': 2}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
    expect(() => PhysicsLayersFile.read([]), throwsFormatException);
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

  test('written as the engine writes it, and read back the same', () {
    const layers = [
      PhysicsLayerEntry(0, name: 'Default'),
      PhysicsLayerEntry(
        2,
        name: 'Coins',
        color: 0xFFFFD54F,
        description: 'Picked up',
        ignores: [2],
      ),
    ];
    final json = PhysicsLayersFile.toJson(layers);
    expect(json, {
      'version': 1,
      'layers': [
        {'index': 0, 'name': 'Default'},
        {
          'index': 2,
          'name': 'Coins',
          'color': 0xFFFFD54F,
          'description': 'Picked up',
          'ignores': [2],
        },
      ],
    });
    expect(
      [for (final l in PhysicsLayersFile.read(json)) l.toJson()],
      [for (final l in layers) l.toJson()],
    );
  });
}
