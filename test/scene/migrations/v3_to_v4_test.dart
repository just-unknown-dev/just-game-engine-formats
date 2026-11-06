// v3 → v4: an animation controller's keyframes become an inline timeline —
// a track per transform channel they set, eased as they were, and the
// events.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/foundation/json_reading.dart';
import 'package:just_game_engine_formats/src/migration/migration_run.dart';
import 'package:just_game_engine_formats/src/scene/migrations/v3_to_v4.dart';
import 'package:test/test.dart';

void main() {
  test('keyframes become an inline timeline that plays the same', () {
    final out = const V3ToV4().apply(
      jsonCopy({
        'version': 3,
        'entities': [
          {
            'name': 'Coin',
            'components': [
              {
                'type': 'AnimationControllerComponent',
                'fields': {
                  'duration': 2.0,
                  'loop': true,
                  'playOnStart': true,
                  'keyframes': [
                    {'time': 1.0, 'posX': 10.0},
                    {
                      'time': 0.0,
                      'posX': 0.0,
                      'scaleY': 2.0,
                      'easing': 'easeIn',
                    },
                  ],
                  'events': [
                    {'time': 0.5, 'name': 'hop'},
                  ],
                },
              },
            ],
          },
        ],
      }),
      MigrationRun(MigrationHooks.none),
    );
    final player =
        ((out['entities'] as List).single['components'] as List).single as Map;
    expect(player['type'], 'TimelinePlayerComponent');
    final fields = player['fields'] as Map;
    expect(fields['playOnStart'], isTrue);
    final inline = fields['inline'] as Map;
    expect(
      [inline['formatVersion'], inline['duration'], inline['wrap']],
      [1, 2.0, 'loop'],
    );
    final tracks = (inline['tracks'] as List).cast<Map>();
    expect(
      [for (final t in tracks) '${t['kind']} ${t['field']} ${t['channel']}'],
      ['property position x', 'property scale y', 'event null null'],
    );
    // Sorted by time; eased in from the first key, linear after the last.
    final keys = (tracks[0]['keys'] as List).cast<Map>();
    expect(keys.map((k) => k['t']), [0.0, 1.0]);
    expect((keys[0]['out'] as List)[0], closeTo(1 / 3, 1e-9));
    expect(keys[1]['i'], 'linear');
    expect(tracks[2]['events'], [
      {'time': 0.5, 'name': 'hop'},
    ]);
  });
}
