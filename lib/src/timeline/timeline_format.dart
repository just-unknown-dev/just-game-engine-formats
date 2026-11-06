/// The timeline file format's version, and bringing an older file up to it.
library;

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import '../migration/component_renames.dart';
import '../migration/migration_hooks.dart';
import '../migration/migration_run.dart';
import 'timeline_migrations.dart';

/// The timeline file format: its current version, and bringing an older
/// file up to it.
///
/// Used for timeline files (`.timeline.json`) and for the inline timelines
/// a `TimelinePlayerComponent` keeps inside a scene.
abstract final class TimelineFormat {
  /// The version this engine writes.
  static const int current = 3;

  /// The version [json] says it is — 1 when it says nothing, as the first
  /// files did not. Throws a [FormatException] when `formatVersion` is not
  /// a whole number from 0 up.
  static int versionOf(Map json) =>
      readFormatVersion(json, 'formatVersion', kind: 'timeline', missing: 1);

  /// [json] brought up to [current] — a new map, typed as `jsonDecode`
  /// types a file; [json] is never changed — with the packages' rules in
  /// [hooks] (none when null).
  ///
  /// Whatever its version, each track keys a package's renamed component
  /// and field by its new name ([MigrationHooks.renamedTypes],
  /// [MigrationHooks.renamedFields]). A file already at [current] that
  /// names none of them is returned as it is.
  ///
  /// Throws an [UnsupportedFormatVersionException] for a file newer than
  /// this engine (see [ensureSupported]), a [FormatException] for a broken
  /// one — a `formatVersion` that is not a whole number, or a value of the
  /// wrong type where a step reads it — and a [StateError] when [hooks]'
  /// renames loop.
  static Map<String, dynamic> migrate(
    Map<String, dynamic> json, {
    MigrationHooks? hooks,
  }) {
    final version = versionOf(json);
    ensureSupported(version);
    final run = MigrationRun(hooks ?? MigrationHooks.none);
    final renames = ComponentRenames.of(run.hooks);
    if (version == current) {
      if (!renames.renameTracks(json, write: false)) return json;
      final out = jsonCopy(json);
      renames.renameTracks(out, write: true);
      return out;
    }
    var out = jsonCopy(json);
    for (final step in TimelineMigrations.chain) {
      if (step.from < version) continue;
      final from = step.from;
      out = jsonCopy(
        readingJson(
          'Timeline format v$from to v${from + 1}',
          () => step.apply(out, run),
        ),
      );
      out['formatVersion'] = from + 1;
    }
    renames.renameTracks(out, write: true);
    return out;
  }

  /// Throws an [UnsupportedFormatVersionException] when [version] is newer
  /// than [current]: this engine cannot know what the newer format added,
  /// and saving what it did understand would quietly drop the rest.
  static void ensureSupported(int version) {
    if (version <= current) return;
    throw UnsupportedFormatVersionException('timeline', version, current);
  }
}
