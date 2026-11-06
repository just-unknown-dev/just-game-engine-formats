/// The scene format's migration chain.
library;

import 'package:meta/meta.dart';

import 'scene_migration.dart';
import 'v0_to_v1.dart';
import 'v10_to_v11.dart';
import 'v1_to_v2.dart';
import 'v2_to_v3.dart';
import 'v3_to_v4.dart';
import 'v4_to_v5.dart';
import 'v5_to_v6.dart';
import 'v6_to_v7.dart';
import 'v7_to_v8.dart';
import 'v8_to_v9.dart';
import 'v9_to_v10.dart';

/// Every migration, in order.
@internal
abstract final class SceneMigrations {
  /// v0 → v1 through v10 → v11, in order. `SceneFormat.migrate` runs each
  /// step whose [SceneMigration.from] is the scene's version at that point,
  /// on a deep copy, and bumps `version` after it.
  static const List<SceneMigration> chain = [
    V0ToV1(),
    V1ToV2(),
    V2ToV3(),
    V3ToV4(),
    V4ToV5(),
    V5ToV6(),
    V6ToV7(),
    V7ToV8(),
    V8ToV9(),
    V9ToV10(),
    V10ToV11(),
  ];
}
