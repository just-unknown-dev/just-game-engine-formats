/// The scene file format's version, and bringing an older scene up to it.
library;

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import '../migration/component_renames.dart';
import '../migration/migration_hooks.dart';
import '../migration/migration_note.dart';
import '../migration/migration_run.dart';
import 'migrations/scene_migrations.dart';
import 'migrations/scene_renames.dart';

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

  /// The engine's own renamed component types, old name → new: scene
  /// format 11 gave every component a name ending in `Component`, tagged
  /// `2D` or `3D` when it has both versions (`RigidBody2D` is
  /// `RigidBody2DComponent`, the 3-D `LightComponent` is
  /// `Light3DComponent`).
  ///
  /// A scene older than v11 is renamed as it migrates. A tool that keeps
  /// component names of its own outside a scene — a mesh library's shapes
  /// — renames its old ones with this.
  static const Map<String, String> renamedComponents =
      ComponentRenames.engineTypes;

  /// The engine's own renamed fields, by component (its name now), old
  /// field name → new: scene format 11 gave a field a 2-D/3-D twin also has
  /// the twin's name (a 2-D light's `colour` is `color`).
  static const Map<String, Map<String, String>> renamedFields =
      ComponentRenames.engineFields;

  /// The version [json] declares; 0 when it declares none. Throws a
  /// [FormatException] when `version` is not a whole number from 0 up.
  static int versionOf(Map json) =>
      readFormatVersion(json, 'version', kind: 'scene', missing: 0);

  /// [json] brought up to [current], applying each of the format's steps
  /// in turn with the packages' rules in [hooks] (none when null — only the
  /// engine's own). Never mutates the input. A migrated scene is typed as
  /// `jsonDecode` types a file — every map a `Map<String, dynamic>`, every
  /// list a `List<dynamic>` — so it can be edited like a freshly read one.
  ///
  /// Whatever its version, a scene's components, what its prefab instances
  /// name and the timelines it keeps inline take a package's renamed
  /// components and fields ([MigrationHooks.renamedTypes],
  /// [MigrationHooks.renamedFields]), and an inline timeline is brought to
  /// the current timeline format. A scene already at [current] that needs
  /// none of that is returned as it is.
  ///
  /// Throws [UnsupportedFormatVersionException] for a scene saved by a newer
  /// engine (a version above [current]) rather than reading it as though it
  /// were this one's, a [FormatException] for a broken one — a `version`
  /// that is not a whole number, or a value of the wrong type where a step
  /// reads it — and a [StateError] when [hooks]' renames loop.
  static Map<String, dynamic> migrate(
    Map<String, dynamic> json, {
    MigrationHooks? hooks,
  }) => migrateWithReport(json, hooks: hooks).scene;

  /// [json] — a scene, or any file that lists `entities` with their
  /// `components` and prefab instances as a scene does, such as an
  /// interface screen — with [hooks]' renamed components and fields applied
  /// ([MigrationHooks.renamedTypes], [MigrationHooks.renamedFields]) and the
  /// timelines it keeps inline brought up to date: what [migrate] does after
  /// the format's steps, whatever the version, without the steps.
  ///
  /// [json] itself when nothing changes; it is never changed. Throws a
  /// [StateError] when [hooks]' renames loop, and a [FormatException] for
  /// an inline timeline that cannot be read.
  static Map<String, dynamic> renameComponents(
    Map<String, dynamic> json, {
    required MigrationHooks hooks,
  }) {
    final renames = ComponentRenames.of(hooks);
    if (!SceneRenames.apply(json, renames, hooks, write: false)) return json;
    final out = jsonCopy(json);
    SceneRenames.apply(out, renames, hooks, write: true);
    return out;
  }

  /// [migrate], and what the migration found: whether anything changed,
  /// entities that need an atlas exported, and the notes a person may want
  /// to read.
  static SceneMigrationResult migrateWithReport(
    Map<String, dynamic> json, {
    MigrationHooks? hooks,
  }) {
    final from = versionOf(json);
    if (from > current) {
      throw UnsupportedFormatVersionException('scene', from, current);
    }
    final run = MigrationRun(hooks ?? MigrationHooks.none);
    if (from == current) {
      final out = renameComponents(json, hooks: run.hooks);
      return SceneMigrationResult(
        scene: out,
        fromVersion: from,
        migrated: !identical(out, json),
      );
    }
    final renames = ComponentRenames.of(run.hooks);
    final out = _steps(json, from, run);
    SceneRenames.apply(out, renames, run.hooks, write: true);
    return SceneMigrationResult(
      scene: out,
      fromVersion: from,
      migrated: true,
      needsAtlas: List.unmodifiable(run.needsAtlas),
      notes: List.unmodifiable(run.notes),
    );
  }

  /// A copy of [json], at version [from], through every step from there.
  static Map<String, dynamic> _steps(
    Map<String, dynamic> json,
    int from,
    MigrationRun run,
  ) {
    var version = from;
    // Each step gets a copy typed as a decoded file, and so does the caller:
    // what a step (or a package's hook) builds with literals is copied too.
    var out = jsonCopy(json);
    for (final step in SceneMigrations.chain) {
      if (step.from != version) continue;
      out = jsonCopy(
        readingJson(
          'Scene format v$version to v${version + 1}',
          () => step.apply(out, run),
        ),
      );
      version++;
      out['version'] = version;
    }
    if (version != current) {
      throw StateError('No migration from scene format v$version to v$current');
    }
    return out;
  }
}

/// A scene brought up to the current format, and what was found on the way.
final class SceneMigrationResult {
  /// The migrated [scene], read at [fromVersion], whether it [migrated],
  /// and what the run found.
  const SceneMigrationResult({
    required this.scene,
    required this.fromVersion,
    required this.migrated,
    this.needsAtlas = const [],
    this.notes = const [],
  });

  /// The scene in the current format — the input itself when nothing
  /// changed.
  final Map<String, dynamic> scene;

  /// The version the input declared.
  final int fromVersion;

  /// Whether anything changed: an older format brought up to date, or — at
  /// any version — a package's renamed components or fields renamed, or a
  /// timeline kept inline brought up to date. When false, [scene] is the
  /// input itself.
  final bool migrated;

  /// Entities whose old animated sprite had no atlas to point at (v2 → v3);
  /// their sheet needs exporting as an atlas before they animate again.
  final List<String> needsAtlas;

  /// What the steps noticed.
  final List<MigrationNote> notes;
}
