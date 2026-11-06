// The naming rules for a scene, as `just game scene new` and the editor's New
// Scene both use them.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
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
}
