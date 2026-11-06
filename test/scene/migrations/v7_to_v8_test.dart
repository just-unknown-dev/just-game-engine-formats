// v7 → v8: physics bodies — one body type, a collision layer and its list,
// the old default drag kept, and a scaled entity's collider divided by its
// scale. (Moved from just_game_engine, which keeps the tests that decode
// the result.)

import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/migration/migration_run.dart';
import 'package:just_game_engine_formats/src/scene/migrations/v7_to_v8.dart';
import 'package:test/test.dart';

Map<String, dynamic> _scene(List<Map<String, dynamic>> components) => {
  'version': 7,
  'entities': [
    {'name': 'Box', 'components': components},
  ],
};

// Only the v7 → v8 step.
(Map<String, dynamic>, MigrationRun) _v8(Map<String, dynamic> json) {
  final run = MigrationRun(MigrationHooks.none);
  final copy = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
  return (const V7ToV8().apply(copy, run), run);
}

Map<String, dynamic> _bodyOf(Map<String, dynamic> out) =>
    ((out['entities'] as List).single['components'] as List).firstWhere(
          (c) => c['type'] == 'PhysicsBodyComponent',
        )['fields']
        as Map<String, dynamic>;

void main() {
  test('Static on becomes the static body type', () {
    final (out, _) = _v8(
      _scene([
        {
          'type': 'PhysicsBodyComponent',
          'fields': {'isStatic': true, 'bodyType': 'dynamic', 'drag': 0.5},
        },
      ]),
    );
    final f = _bodyOf(out);
    expect(f['bodyType'], 'static');
    expect(f.containsKey('isStatic'), isFalse);
    expect(f['drag'], 0.5);
  });

  test('category and mask bits become a layer and its list', () {
    final (out, _) = _v8(
      _scene([
        {
          'type': 'PhysicsBodyComponent',
          'fields': {'categoryBits': 4, 'maskBits': 0xFFFF & ~2},
        },
      ]),
    );
    final f = _bodyOf(out);
    expect(f['layer'], 2);
    expect(f['collidesWith'], 0xFFFF & ~2);
    expect(f.containsKey('categoryBits'), isFalse);
    // Every layer was the grid's answer anyway: left out.
    final all = _bodyOf(
      _v8(
        _scene([
          {
            'type': 'PhysicsBodyComponent',
            'fields': {'categoryBits': 1, 'maskBits': 0xFFFF},
          },
        ]),
      ).$1,
    );
    expect(all.containsKey('collidesWith'), isFalse);
    expect(all.containsKey('layer'), isFalse);
  });

  test('a category of several bits takes the lowest, and says so', () {
    final (out, run) = _v8(
      _scene([
        {
          'type': 'PhysicsBodyComponent',
          'fields': {'categoryBits': 12},
        },
      ]),
    );
    expect(_bodyOf(out)['layer'], 2);
    expect(run.notes.single.message, contains('not one layer'));
  });

  test('a body saved without drag keeps the old default', () {
    final f = _bodyOf(
      _v8(
        _scene([
          {'type': 'PhysicsBodyComponent', 'fields': <String, dynamic>{}},
        ]),
      ).$1,
    );
    expect(f['drag'], 0.98);
  });

  test("a scaled entity's collider is divided by its scale, and noted", () {
    final (out, run) = _v8(
      _scene([
        {
          'type': 'TransformComponent',
          'fields': {
            'scale': {'x': 2.0, 'y': 0.5, 'z': 1.0},
          },
        },
        {
          'type': 'PhysicsBodyComponent',
          'fields': {
            'shape': {'kind': 'rectangle', 'width': 64.0, 'height': 10.0},
          },
        },
      ]),
    );
    final shape = _bodyOf(out)['shape'] as Map;
    expect(shape['width'], 32);
    expect(shape['height'], 20);
    expect(run.notes.single.message, contains('scale'));
  });
}
