// v2 → v3: sprites play from an atlas — an animated sprite becomes a sprite
// animation, the animation state goes, and a sprite's frame is dropped.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/foundation/json_reading.dart';
import 'package:just_game_engine_formats/src/migration/migration_run.dart';
import 'package:just_game_engine_formats/src/scene/migrations/v2_to_v3.dart';
import 'package:test/test.dart';

(List<Map>, MigrationRun) _v3(List<Map<String, dynamic>> components) {
  final run = MigrationRun(MigrationHooks.none);
  final out = const V2ToV3().apply(
    jsonCopy({
      'version': 2,
      'entities': [
        {'name': 'Hero', 'components': components},
      ],
    }),
    run,
  );
  return (
    ((out['entities'] as List).single['components'] as List).cast<Map>(),
    run,
  );
}

void main() {
  test('an animated sprite with no atlas is listed to export one', () {
    final (components, run) = _v3([
      {
        'type': 'SpriteComponent',
        'fields': {'path': 'hero.png', 'frame': 3},
      },
      {'type': 'AnimationStateComponent', 'fields': <String, dynamic>{}},
      {
        'type': 'AnimatedSpriteComponent',
        'fields': {
          'spritePath': 'sprites/hero.png',
          'activeClip': 'run',
          'playOnStart': false,
          'frameWidth': 32,
        },
      },
    ]);
    expect(components.map((c) => c['type']), [
      'SpriteComponent',
      'SpriteAnimationComponent',
    ]);
    expect(components[0]['fields'], {'path': 'hero.png'});
    expect(components[1]['fields'], {
      'atlasPath': 'sprites/hero.json',
      'clip': 'run',
      'playOnStart': false,
      'speed': 1.0,
      'flipX': false,
      'flipY': false,
      'tint': null,
      'pixelArt': false,
    });
    expect(run.needsAtlas, ['Hero']);
  });

  test('one with an atlas keeps it, and needs nothing', () {
    final (components, run) = _v3([
      {
        'type': 'AnimatedSpriteComponent',
        'fields': {'jsonPath': 'atlases/hero.json', 'activeClip': 'idle'},
      },
    ]);
    expect(
      (components.single['fields'] as Map)['atlasPath'],
      'atlases/hero.json',
    );
    expect((components.single['fields'] as Map)['playOnStart'], isTrue);
    expect(run.needsAtlas, isEmpty);
  });
}
