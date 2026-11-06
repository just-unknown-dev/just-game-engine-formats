/// The steps between timeline format versions.
library;

import 'package:meta/meta.dart';

import '../migration/component_renames.dart';
import '../migration/migration_hooks.dart';
import '../migration/migration_run.dart';

/// One step of the timeline-format migration chain: from version [from] to
/// [from] + 1.
@internal
abstract class TimelineMigration {
  /// Const constructor so subclasses can be const.
  const TimelineMigration();

  /// The version this step reads; it writes [from] + 1.
  int get from;

  /// Rewrites [json] (a private copy) in place and returns it; [run] holds
  /// the packages' rules.
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run);
}

/// Every timeline step, in order.
@internal
abstract final class TimelineMigrations {
  /// v1 → v2, then v2 → v3. `TimelineFormat.migrate` runs each from the
  /// file's version on, on a copy, and sets `formatVersion` after it.
  static const List<TimelineMigration> chain = [
    TimelineV1ToV2(),
    TimelineV2ToV3(),
  ];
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
@internal
class TimelineV1ToV2 extends TimelineMigration {
  /// The step; it has no settings, and [TimelineMigrations.chain] holds it.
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
/// engine's renames of scene v11 ([ComponentRenames.engineTypes]) and a
/// package's own ([MigrationHooks.renamedTypes]) — and a renamed field
/// under its new name ([ComponentRenames.engineFields]: a 2-D light's
/// `colour` is `color`).
@internal
class TimelineV2ToV3 extends TimelineMigration {
  /// The step; it has no settings, and [TimelineMigrations.chain] holds it.
  const TimelineV2ToV3();

  @override
  int get from => 2;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    ComponentRenames.formatEleven(run.hooks).renameTracks(json, write: true);
    return json;
  }
}
