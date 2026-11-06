/// What every scene load does, whatever the scene's version.
library;

import 'package:meta/meta.dart';

import '../../migration/component_renames.dart';
import '../../migration/migration_hooks.dart';
import '../../timeline/timeline_format.dart';

/// A package's renamed components and fields, applied to a scene of any
/// version, and the timelines it keeps inline brought up to date.
///
/// The format steps run once per file: a scene saved at the current version
/// never goes through them again. A package renames its saved components
/// whenever it likes ([MigrationHooks.renamedTypes],
/// [MigrationHooks.renamedFields]), so its renames are applied on every
/// load instead, after the steps.
@internal
abstract final class SceneRenames {
  /// The component that keeps a timeline inline, in its `inline` field.
  static const String timelinePlayer = 'TimelinePlayerComponent';

  /// Applies [renames] — in place when [write] — to [scene]'s entities, and
  /// says whether anything changes:
  /// - each component's type and fields;
  /// - what a prefab instance names: the components and fields it changes,
  ///   the components it adds and the types it takes off;
  /// - each timeline kept inline — by a component, or by what a prefab
  ///   instance changes or adds — brought to the current timeline format
  ///   with [hooks], which renames what its tracks key.
  ///
  /// Without [write] it only looks; it never changes the scene then.
  static bool apply(
    Map<String, dynamic> scene,
    ComponentRenames renames,
    MigrationHooks hooks, {
    required bool write,
  }) {
    final entities = scene['entities'];
    if (entities is! List) return false;
    var changed = false;
    for (final entity in entities.whereType<Map>()) {
      final components = entity['components'];
      if (components is List) {
        for (final c in components.whereType<Map>()) {
          final type = renames.typeOf(c['type']);
          if (renames.renameComponent(c, write: write)) changed = true;
          if (_inline(type, c['fields'], hooks, write: write)) changed = true;
        }
      }
      final block = entity['prefab'];
      if (block is Map) {
        if (renames.renameInPrefab(block, write: write)) changed = true;
        if (_inlineInPrefab(block, renames, hooks, write: write)) {
          changed = true;
        }
      }
    }
    return changed;
  }

  /// The timeline a component of [type] (its name now) keeps in [fields],
  /// brought up to date; whether it changes.
  static bool _inline(
    Object? type,
    Object? fields,
    MigrationHooks hooks, {
    required bool write,
  }) {
    if (type != timelinePlayer || fields is! Map) return false;
    final timeline = _timeline(fields['inline'], hooks);
    if (timeline == null) return false;
    if (write) fields['inline'] = timeline;
    return true;
  }

  /// The timelines a prefab instance's [block] changes (an override of a
  /// player's `inline`) or adds (a player it adds), brought up to date;
  /// whether any changes.
  static bool _inlineInPrefab(
    Map block,
    ComponentRenames renames,
    MigrationHooks hooks, {
    required bool write,
  }) {
    var changed = false;
    final overrides = block['overrides'];
    for (final o
        in overrides is List ? overrides.whereType<Map>() : const <Map>[]) {
      if (renames.typeOf(o['component']) != timelinePlayer ||
          o['field'] != 'inline') {
        continue;
      }
      final timeline = _timeline(o['value'], hooks);
      if (timeline == null) continue;
      changed = true;
      if (write) o['value'] = timeline;
    }
    final added = block['addedComponents'];
    for (final a in added is List ? added.whereType<Map>() : const <Map>[]) {
      final component = a['component'];
      if (component is Map &&
          _inline(
            renames.typeOf(component['type']),
            component['fields'],
            hooks,
            write: write,
          )) {
        changed = true;
      }
    }
    return changed;
  }

  /// [value], a timeline kept inline, in the current timeline format with
  /// [hooks]' renames; null when it is not a timeline, or already is.
  static Map<String, dynamic>? _timeline(Object? value, MigrationHooks hooks) {
    if (value is! Map) return null;
    final timeline = value is Map<String, dynamic>
        ? value
        : value.cast<String, dynamic>();
    final out = TimelineFormat.migrate(timeline, hooks: hooks);
    return identical(out, timeline) ? null : out;
  }
}
