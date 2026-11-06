// MigrationHooks: what a package adds, kept per engine. None adds nothing
// and cannot be added to.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('MigrationHooks.none adds nothing and cannot be added to', () {
    expect(MigrationHooks.none.v0Components, isEmpty);
    expect(MigrationHooks.none.perEntity(3), isEmpty);
    expect(MigrationHooks.none.perType(6), isEmpty);
    expect(MigrationHooks.none.perTrack, isEmpty);
    expect(MigrationHooks.none.targetPairs, isEmpty);
    expect(MigrationHooks.none.renamedTypes, isEmpty);
    expect(MigrationHooks.none.renamedFields, isEmpty);
    expect(
      () => MigrationHooks.none.renamedTypes['A'] = 'AComponent',
      throwsUnsupportedError,
    );
    expect(
      () => MigrationHooks.none.renamedFields['AComponent'] = {'a': 'b'},
      throwsUnsupportedError,
    );
  });

  test('each set of hooks keeps its own rules', () {
    final a = MigrationHooks(), b = MigrationHooks();
    a.renamedTypes['Old'] = 'NewComponent';
    a.renamedFields['NewComponent'] = {'speed': 'velocity'};
    a.perEntity(2).add((entity, scene) {});
    expect(b.renamedTypes, isEmpty);
    expect(b.renamedFields, isEmpty);
    expect(b.perEntity(2), isEmpty);
    expect(a.renamedTypes, {'Old': 'NewComponent'});
  });
}
