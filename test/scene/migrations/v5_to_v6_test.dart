// v5 → v6: every entity is 3-D — transforms gain z and a three-angle
// rotation, parent offsets go (a stale one is noted), the old node tree
// goes, and inline timelines come up to date. (Moved from just_game_engine,
// which keeps the tests that load the result.)

import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:just_game_engine_formats/src/migration/migration_run.dart';
import 'package:just_game_engine_formats/src/scene/migrations/v5_to_v6.dart';
import 'package:test/test.dart';

/// A version-5 scene shaped like level_01: a Level Map at the origin with a
/// child whose saved offset is stale, a spinning coin with an inline
/// timeline, a tilted thing and a moving thing.
Map<String, dynamic> _v5() =>
    jsonDecode('''
{
  "version": 5,
  "name": "level",
  "root": {"name": "root", "localPosition": {"dx": 0.0, "dy": 0.0},
           "localRotation": 0.0, "localScale": 1.0, "isActive": true,
           "children": []},
  "entities": [
    {"name": "Level Map", "parentName": null, "components": [
      {"type": "TransformComponent", "fields": {
        "position": {"x": 0.0, "y": 0.0}, "rotation": 0.0,
        "scale": {"x": 1.0, "y": 1.0, "z": 1.0},
        "rotationX": 0.0, "rotationY": 0.0}}]},
    {"name": "Tiles_0", "parentName": "Level Map", "components": [
      {"type": "TransformComponent", "fields": {
        "position": {"x": 96.0, "y": -416.0}, "rotation": 0.5,
        "scale": {"x": 1.0, "y": 1.0, "z": 1.0},
        "rotationX": 0.25, "rotationY": -0.5}},
      {"type": "ParentComponent", "fields": {
        "parentId": 0, "localOffset": {"dx": 128.0, "dy": -256.0},
        "localRotation": 0.0}}]},
    {"name": "Coin", "parentName": null, "components": [
      {"type": "TransformComponent", "fields": {
        "position": {"x": 5.0, "y": 6.0}, "rotation": 0.0,
        "scale": {"x": 1.0, "y": 1.0, "z": 1.0}}},
      {"type": "VelocityComponent", "fields": {
        "velocity": {"x": 3.0, "y": 4.0}, "maxSpeed": 10.0}},
      {"type": "TimelinePlayerComponent", "fields": {
        "timelinePath": "",
        "inline": {"formatVersion": 1, "duration": 1.0, "fps": 30,
          "wrap": "loop", "tracks": [
            {"kind": "property", "component": "TransformComponent",
             "field": "rotation", "keys": [{"t": 0.0, "v": 0.0}]},
            {"kind": "property", "component": "TransformComponent",
             "field": "position", "channel": "y", "keys": []}
          ]},
        "playOnStart": true, "speed": 1.0, "wrap": "fromTimeline",
        "listenSignal": ""}}]}
  ],
  "editor": {"guides": []}
}
''')
        as Map<String, dynamic>;

Map<String, dynamic> _fields(
  Map<String, dynamic> scene,
  String name,
  String type,
) {
  final e = (scene['entities'] as List).cast<Map>().firstWhere(
    (e) => e['name'] == name,
  );
  return ((e['components'] as List).cast<Map>().firstWhere(
            (c) => c['type'] == type,
          )['fields']
          as Map)
      .cast<String, dynamic>();
}

/// A migration run with [hooks], or none.
MigrationRun _run([MigrationHooks? hooks]) =>
    MigrationRun(hooks ?? MigrationHooks.none);

void main() {
  test('transforms get z and a three-angle rotation', () {
    final out = const V5ToV6().apply(_v5(), _run());
    final t = _fields(out, 'Tiles_0', 'TransformComponent');
    expect(t['position'], {'x': 96.0, 'y': -416.0, 'z': 0.0});
    expect(t['rotation'], {'x': 0.25, 'y': -0.5, 'z': 0.5});
    expect(t.containsKey('rotationX'), isFalse);
    expect(t.containsKey('rotationY'), isFalse);
    final flat = _fields(out, 'Coin', 'TransformComponent');
    expect(flat['rotation'], {'x': 0.0, 'y': 0.0, 'z': 0.0});
    expect(_fields(out, 'Coin', 'VelocityComponent')['velocity'], {
      'x': 3.0,
      'y': 4.0,
      'z': 0.0,
    });
  });

  test('parent offsets go, the stale one is reported, root goes', () {
    final run = _run();
    final out = const V5ToV6().apply(_v5(), run);
    final link = _fields(out, 'Tiles_0', 'ParentComponent');
    expect(link.keys, ['parentId']);
    expect(run.notes, hasLength(1));
    expect(run.notes.single.fromVersion, 5);
    expect(run.notes.single.message, contains('Tiles_0'));
    expect(out.containsKey('root'), isFalse);
    expect(out['mode'], '2d');
    expect(out.keys.take(3), ['version', 'name', 'mode']);
    expect(out['editor'], {'guides': []}, reason: 'left alone');
  });

  test('inline timelines move to the current timeline format', () {
    final out = const V5ToV6().apply(_v5(), _run());
    final inline =
        _fields(out, 'Coin', 'TimelinePlayerComponent')['inline'] as Map;
    expect(inline['formatVersion'], TimelineFormat.current);
    final tracks = (inline['tracks'] as List).cast<Map>();
    expect(tracks[0]['field'], 'rotation');
    expect(tracks[0]['channel'], 'z');
    expect(tracks[1]['channel'], 'y', reason: 'position tracks unchanged');
  });

  test('a kit can add its own rules', () {
    final hooks = MigrationHooks();
    hooks.perType(5)['TransformComponent'] = (f) => f['seen'] = true;
    final out = const V5ToV6().apply(_v5(), _run(hooks));
    expect(_fields(out, 'Coin', 'TransformComponent')['seen'], isTrue);
  });
}
