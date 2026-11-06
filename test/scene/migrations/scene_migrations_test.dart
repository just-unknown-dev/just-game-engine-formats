// The scene format's chain: one step per version below the current one, in
// order, and every step a package can hook runs its hooks.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/scene/migrations/scene_migrations.dart';
import 'package:test/test.dart';

void main() {
  test('every step from v0 is in the chain, in order', () {
    final froms = [for (final m in SceneMigrations.chain) m.from];
    expect(froms, List.generate(SceneFormat.current, (i) => i));
  });

  test('every step a package can hook runs its hooks, and no other is '
      'taken', () {
    final last = SceneMigrations.chain.last.from;
    final hooks = MigrationHooks();
    final entitySteps = <int>[], typeSteps = <int>[];
    for (var from = 1; from <= last; from++) {
      final step = from;
      hooks.perEntity(step).add((entity, scene) => entitySteps.add(step));
      if (step >= 5) {
        hooks.perType(step)['KitThing'] = (fields) => typeSteps.add(step);
      }
    }
    SceneFormat.migrate({
      'version': 1,
      'entities': [
        {
          'name': 'E',
          'components': [
            {'type': 'KitThing', 'fields': <String, dynamic>{}},
          ],
        },
      ],
    }, hooks: hooks);
    expect(entitySteps, [for (var i = 1; i <= last; i++) i]);
    expect(typeSteps, [for (var i = 5; i <= last; i++) i]);
    // MigrationHooks keeps its own count of the steps: it must match.
    expect(() => hooks.perEntity(0), throwsRangeError);
    expect(() => hooks.perEntity(last + 1), throwsRangeError);
    expect(() => hooks.perType(4), throwsRangeError);
    expect(() => hooks.perType(last + 1), throwsRangeError);
  });
}
