/// Versions of the timeline file format, and the steps between them.
library;

import '../scene/migration_hooks.dart';
import '../scene/scene_migrations.dart';
import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

/// One step of the timeline-format migration chain: from version [from] to
/// [from] + 1.
abstract class TimelineMigration {
  /// Const constructor so subclasses can be const.
  const TimelineMigration();

  /// The version this step reads; it writes [from] + 1.
  int get from;

  /// Rewrites [json] (a private copy) in place and returns it; [run] holds
  /// the packages' rules.
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run);
}

/// Rewrites one track of a version-1 timeline for version 2. Returns the
/// track, changed or not, or null to drop it.
typedef TrackMigration =
    Map<String, dynamic>? Function(Map<String, dynamic> track);

/// The timeline file format: its current version, and bringing an older
/// file up to it.
///
/// Used for timeline files (`.timeline.json`) and for the inline timelines
/// a `TimelinePlayerComponent` keeps inside a scene.
abstract final class TimelineFormat {
  /// The version this engine writes.
  static const int current = 3;

  /// Every step, in order.
  static const List<TimelineMigration> chain = [
    TimelineV1ToV2(),
    TimelineV2ToV3(),
  ];

  /// The version [json] says it is — 1 when it says nothing, as the first
  /// files did not. Throws a [FormatException] when `formatVersion` is not
  /// a whole number from 0 up.
  static int versionOf(Map<String, dynamic> json) =>
      readFormatVersion(json, 'formatVersion', kind: 'timeline', missing: 1);

  /// [json] brought up to [current] — a new map, typed as `jsonDecode`
  /// types a file; [json] is never changed — with the packages' rules in
  /// [hooks] (none when null). One already at [current] is returned as it
  /// is.
  ///
  /// Throws an [UnsupportedFormatVersionException] for a file newer than
  /// this engine (see [ensureSupported]), and a [FormatException] for a
  /// broken one: a `formatVersion` that is not a whole number, or a value of
  /// the wrong type where a step reads it.
  static Map<String, dynamic> migrate(
    Map<String, dynamic> json, {
    MigrationHooks? hooks,
  }) {
    final version = versionOf(json);
    ensureSupported(version);
    if (version >= current) return json;
    final run = MigrationRun(hooks ?? MigrationHooks.none);
    var out = jsonCopy(json);
    for (final step in chain) {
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

/// v1 → v2: rotation became three angles.
///
/// A transform's rotation used to be one angle (`rotation`, about Z) plus
/// two hidden tilts (`rotationX`, `rotationY`); it is now one field,
/// `rotation: {x, y, z}`. So a track keying `rotation` keys its `z`
/// channel, and the tilts' tracks key `x` and `y`. Values were radians and
/// still are; nothing else about a track changes.
///
/// A parent link's offset is no longer saved — it follows from where
/// things are — so a track keying `ParentComponent.localOffset` or
/// `.localRotation` has nothing to key and is dropped.
///
/// A package with its own renamed fields adds rules to
/// [MigrationHooks.perTrack].
class TimelineV1ToV2 extends TimelineMigration {
  /// The step; it has no settings, and [TimelineFormat.chain] holds it.
  const TimelineV1ToV2();

  @override
  int get from => 1;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final perTrack = run.hooks.perTrack;
    final tracks = json['tracks'];
    if (tracks is! List) return json;
    final out = <Object?>[];
    for (final t in tracks) {
      if (t is! Map<String, dynamic>) {
        out.add(t);
        continue;
      }
      Map<String, dynamic>? track = _builtIn(t);
      for (final rule in perTrack) {
        if (track == null) break;
        track = rule(track);
      }
      if (track != null) out.add(track);
    }
    json['tracks'] = out;
    return json;
  }

  static Map<String, dynamic>? _builtIn(Map<String, dynamic> track) {
    if (track['kind'] != 'property') return track;
    final component = track['component'];
    final field = track['field'];
    final channel = (track['channel'] as String?) ?? '';
    if (component == 'TransformComponent') {
      switch (field) {
        case 'rotation' when channel.isEmpty:
          track['channel'] = 'z';
        case 'rotationX':
          track['field'] = 'rotation';
          track['channel'] = 'x';
        case 'rotationY':
          track['field'] = 'rotation';
          track['channel'] = 'y';
      }
    }
    if (component == 'ParentComponent' &&
        (field == 'localOffset' || field == 'localRotation')) {
      return null;
    }
    return track;
  }
}

/// v2 → v3: a track keys a renamed component under its new name — the
/// engine's renames of scene v11 ([V10ToV11.renames]) and a package's own
/// ([MigrationHooks.renamedTypes]) — and a renamed field under its new name
/// ([V10ToV11.renamedFields]: a 2-D light's `colour` is `color`).
class TimelineV2ToV3 extends TimelineMigration {
  /// The step; it has no settings, and [TimelineFormat.chain] holds it.
  const TimelineV2ToV3();

  @override
  int get from => 2;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final names = {...V10ToV11.renames, ...run.hooks.renamedTypes};
    final tracks = json['tracks'];
    if (tracks is! List) return json;
    for (final track in tracks.whereType<Map>()) {
      final renamed = names[track['component']];
      if (renamed != null) track['component'] = renamed;
      final field = V10ToV11.renamedFields[track['component']]?[track['field']];
      if (field != null) track['field'] = field;
    }
    return json;
  }
}
