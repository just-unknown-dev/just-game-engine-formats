/// The scenes a new level starts from.
library;

import 'dart:convert';
import 'dart:math' as math;

import '../foundation/json_reading.dart';
import 'scene_format.dart';

/// The scene a new level starts from, as its file holds it.
///
/// The editor's New Scene and `just game scene new` both write these, so a level
/// made either way is the same file. They are the engine's components in
/// their saved form — every field written, as the scene codec writes them —
/// and the editor's tests check that encoding the live components still
/// gives exactly this.
///
/// Each call returns a new scene, typed as `jsonDecode` types a file, to
/// change as freely as one read from disk.
abstract final class SceneStarters {
  /// The 2-D starter, called [name]: a camera following whatever the game
  /// tags `player` and confined to a 4000 × 800 `LevelBounds`, and a
  /// `PlayerSpawn` for the game's `player` spawner.
  static Map<String, dynamic> twoD(String name) => jsonCopy({
    'version': SceneFormat.current,
    'name': name,
    'mode': '2d',
    'entities': [
      _entity('MainCamera', [
        _transform(2000, 400, 0),
        _virtualCamera(follow: {'tag': 'player'}, projection: 'orthographic'),
        {
          'type': 'CameraFramingComponent',
          'fields': {
            'screenX': 0.0,
            'screenY': 0.0,
            'deadZoneWidth': 0.1,
            'deadZoneHeight': 0.1,
            'softZoneWidth': 0.8,
            'softZoneHeight': 0.8,
            'dampingX': 0.5,
            'dampingY': 0.5,
            'lookaheadTime': 0.0,
            'lookaheadSmoothing': 0.3,
            'followX': true,
            'followY': true,
          },
        },
        {
          'type': 'CameraConfinerComponent',
          'fields': {'boundsName': 'LevelBounds', 'damping': 0.0},
        },
      ]),
      _entity('LevelBounds', [
        _transform(2000, 400, 0),
        {
          'type': 'CameraBoundsComponent',
          'fields': {'width': 4000.0, 'height': 800.0},
        },
      ]),
      _entity('PlayerSpawn', [_transform(200, 400, 0), _spawn('player')]),
    ],
  });

  /// The 3-D starter, called [name], in metres: a perspective camera 8 m
  /// back and 3 m up, pitched to look at the origin and seeing from 0.1 m
  /// to 500 m, and a `PlayerSpawn` there. None of the 2-D starter's confiner
  /// or bounds, which are 2-D only.
  static Map<String, dynamic> threeD(String name) {
    const back = 8.0, up = 3.0;
    return jsonCopy({
      'version': SceneFormat.current,
      'name': name,
      'mode': '3d',
      'entities': [
        _entity('MainCamera', [
          // −Z is back and −Y is up, since +Y is down.
          _transform(0, -up, -back, pitch: -math.atan2(up, back)),
          _virtualCamera(
            follow: null,
            projection: 'perspective',
            nearClip: 0.1,
            farClip: 500.0,
          ),
        ]),
        _entity('PlayerSpawn', [_transform(0, 0, 0), _spawn('player')]),
      ],
    });
  }

  /// The starter for [mode] (`'2d'` or `'3d'`), called [name].
  static Map<String, dynamic> forMode(String name, {String mode = '2d'}) =>
      switch (mode) {
        '2d' => twoD(name),
        '3d' => threeD(name),
        _ => throw ArgumentError.value(mode, 'mode', "Not '2d' or '3d'"),
      };

  /// [scene] as its file holds it: JSON indented by two spaces, with no
  /// newline at the end — what the editor writes.
  static String encode(Map<String, dynamic> scene) =>
      const JsonEncoder.withIndent('  ').convert(scene);

  static Map<String, dynamic> _entity(
    String name,
    List<Map<String, dynamic>> components,
  ) => {'name': name, 'parentName': null, 'components': components};

  static Map<String, double> _xyz(double x, double y, double z) => {
    'x': x,
    'y': y,
    'z': z,
  };

  static Map<String, dynamic> _transform(
    double x,
    double y,
    double z, {
    double pitch = 0,
  }) => {
    'type': 'TransformComponent',
    'fields': {
      'position': _xyz(x, y, z),
      'rotation': _xyz(pitch, 0, 0),
      'scale': _xyz(1, 1, 1),
    },
  };

  static Map<String, dynamic> _virtualCamera({
    required Map<String, dynamic>? follow,
    required String projection,
    double nearClip = -10000.0,
    double farClip = 10000.0,
  }) => {
    'type': 'VirtualCameraComponent',
    'fields': {
      'priority': 10,
      'enabled': true,
      'standbyUpdate': 'never',
      'follow': follow,
      'zoom': 1.0,
      'dutch': 0.0,
      'projection': projection,
      'fieldOfView': math.pi / 3,
      'nearClip': nearClip,
      'farClip': farClip,
    },
  };

  static Map<String, dynamic> _spawn(String spawner) => {
    'type': 'SpawnComponent',
    'fields': {'spawner': spawner},
  };
}
