// The scene format as a whole: versions, refusing files from a newer
// engine, never changing the caller's map, saying whether anything
// changed, and the engine's renamed components for tools of their own.

import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('a file without a version is v0', () {
    expect(SceneFormat.versionOf({'entities': []}), 0);
    expect(SceneFormat.versionOf({'version': 5}), 5);
  });

  test('a v0 scene comes out current, and the input is untouched', () {
    final v0 = <String, dynamic>{
      'name': 'old',
      'entities': [
        {
          'name': 'Box',
          'parentName': null,
          'components': [
            {'type': 'Transform', 'x': 1.0, 'y': 2.0},
          ],
        },
      ],
    };
    final before = jsonEncode(v0);
    final result = SceneFormat.migrateWithReport(v0);
    expect(result.fromVersion, 0);
    expect(result.migrated, isTrue);
    expect(result.scene['version'], SceneFormat.current);
    expect(jsonEncode(v0), before);
  });

  test('a current scene is returned as it is, and says nothing changed', () {
    final now = <String, dynamic>{
      'version': SceneFormat.current,
      'name': 's',
      'entities': [
        {
          'name': 'Box',
          'components': [
            {'type': 'TransformComponent', 'fields': <String, dynamic>{}},
          ],
        },
      ],
    };
    final result = SceneFormat.migrateWithReport(now);
    expect(identical(result.scene, now), isTrue);
    expect(result.migrated, isFalse);
    expect(result.notes, isEmpty);
    expect(identical(SceneFormat.migrate(now), now), isTrue);
  });

  test('a scene from a newer engine is refused, as a FormatException', () {
    final newer = {'version': SceneFormat.current + 1, 'entities': []};
    expect(
      () => SceneFormat.migrate(newer),
      throwsA(
        isA<UnsupportedFormatVersionException>()
            .having((e) => e.kind, 'kind', 'scene')
            .having((e) => e.found, 'found', SceneFormat.current + 1)
            .having((e) => e.supported, 'supported', SceneFormat.current),
      ),
    );
    expect(() => SceneFormat.migrate(newer), throwsFormatException);
  });

  test("the engine's renamed components: each ends in Component, none "
      'twice', () {
    final names = SceneFormat.renamedComponents.values.toList();
    expect(names.where((n) => !n.endsWith('Component')), isEmpty);
    expect(names.toSet(), hasLength(names.length));
    expect(SceneFormat.renamedComponents['Cube3D'], 'Cube3DComponent');
    expect(SceneFormat.renamedComponents['LightComponent'], 'Light3DComponent');
    expect(SceneFormat.renamedFields['Light2DComponent'], {
      'colour': 'color',
      'castsShadows': 'castShadows',
    });
  });
}
