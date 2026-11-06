// v4 → v5: text and buttons keep the look the old painter gave them, now
// saved with them.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/foundation/json_reading.dart';
import 'package:just_game_engine_formats/src/migration/migration_run.dart';
import 'package:just_game_engine_formats/src/scene/migrations/v4_to_v5.dart';
import 'package:test/test.dart';

void main() {
  test("text and a button's label get the style they were drawn with", () {
    final out = const V4ToV5().apply(
      jsonCopy({
        'version': 4,
        'entities': [
          {
            'name': 'UI',
            'components': [
              {
                'type': 'TextComponent',
                'fields': {'textValue': 'Hi', 'width': 100},
              },
              {'type': 'ButtonComponent', 'fields': <String, dynamic>{}},
            ],
          },
        ],
      }),
      MigrationRun(MigrationHooks.none),
    );
    final components = ((out['entities'] as List).single['components'] as List)
        .cast<Map>();
    expect(components[0]['fields'], {
      'width': 100,
      'textValue': 'Hi',
      'style': {'size': 16.0, 'color': 0xFFFFFFFF},
      'styleRole': 'body',
      'align': 'center',
      'overflow': 'visible',
      'wrap': false,
      'revealSpeed': 0.0,
    });
    expect(components[1]['fields'], {
      'label': 'Button',
      'labelStyle': {'size': 13.0, 'weight': 700, 'color': 0xFFFFFFFF},
    });
  });
}
