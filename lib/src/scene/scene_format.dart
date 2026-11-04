library;

import 'migration_hooks.dart';
import 'scene_migrations.dart';
import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

export 'migration_hooks.dart';
export '../foundation/unsupported_format_version.dart';

/// The saved scene format's version, and how older files are brought up to
/// date.
///
/// A file without a `version` key is v0: the original format, where the
/// core components were stored flat (`{type, width, height, ...}`) and the
/// rest under `fields` with a `customComponentId`. v1 stores every component
/// as `{type, fields}`.
///
/// Migration happens in memory on every load — the engine's scene loader
/// and the editor's — and never rewrites a file by itself. A migrated scene
/// is written in the current format the next time it is saved.
abstract final class SceneFormat {
  /// The version this engine writes.
  static const int current = 11;

  /// The version [json] declares; 0 when it declares none. Throws a
  /// [FormatException] when `version` is not a whole number from 0 up.
  static int versionOf(Map<String, dynamic> json) =>
      readFormatVersion(json, 'version', kind: 'scene', missing: 0);

  /// [json] brought up to [current], applying each [SceneMigration] in turn
  /// with the packages' rules in [hooks] (none when null — only the engine's
  /// own). Returns the input unchanged if it is already current. Never
  /// mutates the input. A migrated scene is typed as `jsonDecode` types a
  /// file — every map a `Map<String, dynamic>`, every list a
  /// `List<dynamic>` — so it can be edited like a freshly read one.
  ///
  /// Throws [UnsupportedFormatVersionException] for a scene saved by a newer
  /// engine (a version above [current]) rather than reading it as though it
  /// were this one's, and a [FormatException] for a broken one: a `version`
  /// that is not a whole number, or a value of the wrong type where a step
  /// reads it.
  static Map<String, dynamic> migrate(
    Map<String, dynamic> json, {
    MigrationHooks? hooks,
  }) => migrateWithReport(json, hooks: hooks).scene;

  /// [migrate], and what the migration found: entities that need an atlas
  /// exported, and the notes a person may want to read.
  static SceneMigrationResult migrateWithReport(
    Map<String, dynamic> json, {
    MigrationHooks? hooks,
  }) {
    final from = versionOf(json);
    var version = from;
    if (version > current) {
      throw UnsupportedFormatVersionException('scene', version, current);
    }
    if (version == current) {
      return SceneMigrationResult(scene: json, fromVersion: from);
    }
    final run = MigrationRun(hooks ?? MigrationHooks.none);
    // Each step gets a copy typed as a decoded file, and so does the caller:
    // what a step (or a package's hook) builds with literals is copied too.
    var out = jsonCopy(json);
    for (final step in SceneMigrations.chain) {
      if (step.from != version) continue;
      final from = step.from;
      out = jsonCopy(
        readingJson(
          'Scene format v$from to v${from + 1}',
          () => step.apply(out, run),
        ),
      );
      version = from + 1;
      out['version'] = version;
    }
    if (version != current) {
      throw StateError('No migration from scene format v$version to v$current');
    }
    return SceneMigrationResult(
      scene: out,
      fromVersion: from,
      needsAtlas: List.unmodifiable(run.needsAtlas),
      notes: List.unmodifiable(run.notes),
    );
  }
}
