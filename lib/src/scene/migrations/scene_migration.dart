/// What a step of the scene format's migration chain is.
library;

import 'package:meta/meta.dart';

import '../../migration/migration_run.dart';

/// One step of the scene-format migration chain: from version [from] to
/// [from] + 1.
@internal
abstract class SceneMigration {
  /// Const constructor so subclasses can be const.
  const SceneMigration();

  /// The scene version this step reads; it leaves the scene at [from] + 1.
  int get from;

  /// Rewrites [json] (a private copy) in place and returns it. [run] holds
  /// the packages' rules ([MigrationRun.hooks]) and collects what the step
  /// notices.
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run);
}
