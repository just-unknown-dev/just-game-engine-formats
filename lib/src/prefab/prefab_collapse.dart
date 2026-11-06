/// Working out what prefab instances change: what an editor saves.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import 'prefab_expander.dart';
import 'prefab_file.dart';
import 'prefab_instance.dart';
import 'prefab_node.dart';

/// Works out what an instance changes, from its entities as they are now
/// against what its prefab makes on its own: what an editor saves. The
/// inverse of [PrefabExpander].
abstract final class PrefabCollapse {
  /// The components that link entities into a tree — saved with each
  /// entity, made again from where it stands in the prefab — never a
  /// change.
  static const Set<String> links = {'ParentComponent', 'ChildrenComponent'};

  /// The instance of the prefab at [path] whose entities, by their paths,
  /// are [current], made from [made] (the prefab's own, from
  /// [PrefabExpander.expand] of a plain instance). Reads [made] and
  /// [current]; changes neither.
  ///
  /// The top entity's name and switch are the scene entry's, not changes.
  /// Entities in [current] the prefab does not make are not part of the
  /// instance: whoever saves keeps them as entities of their own.
  static PrefabInstance diff(
    String path,
    List<PrefabNode> made,
    List<PrefabNode> current,
  ) {
    final now = {for (final n in current) n.path: n};
    final removed = <String>[];
    final overrides = <PrefabOverride>[];
    final added = <String, List<Map<String, dynamic>>>{};
    final takenOff = <String, List<String>>{};
    final names = <String, String>{};
    final enabled = <String, bool>{};
    final gone = <String>{};
    for (final m in made) {
      final n = now[m.path];
      if (n == null) {
        gone.add(m.path);
        // Only the highest gone: what is under it goes with it.
        if (m.parent == null || !gone.contains(m.parent)) removed.add(m.path);
        continue;
      }
      if (m.parent != null) {
        if (n.name != m.name) names[m.path] = n.name;
        if (n.enabled != m.enabled) enabled[m.path] = n.enabled;
      }
      final before = {
        for (final c in m.components)
          if (!links.contains(c['type'])) c['type'] as String: c,
      };
      final after = {
        for (final c in n.components)
          if (!links.contains(c['type'])) c['type'] as String: c,
      };
      final off = [
        for (final type in before.keys)
          if (!after.containsKey(type)) type,
      ];
      if (off.isNotEmpty) takenOff[m.path] = off;
      for (final MapEntry(key: type, value: c) in after.entries) {
        final was = before[type];
        if (was == null) {
          (added[m.path] ??= []).add(jsonCopy(c));
          continue;
        }
        final wasFields = (was['fields'] as Map?) ?? const {};
        final fields = (c['fields'] as Map?) ?? const {};
        for (final MapEntry(:key, :value) in fields.entries) {
          if (!_same(value, wasFields[key])) {
            overrides.add(
              PrefabOverride(
                target: m.path,
                component: type,
                field: '$key',
                value: copyJsonValue(value),
              ),
            );
          }
        }
      }
    }
    return PrefabInstance(
      path: path,
      overrides: overrides,
      removed: removed,
      addedComponents: added,
      removedComponents: takenOff,
      names: names,
      enabled: enabled,
    );
  }

  /// The inverse of [PrefabExpander.expandScene]: a scene's entries, one per
  /// entity in tree order, with each instance's entries folded back into
  /// one — its top's name, parent and switch, and a `prefab` block of what
  /// it changes now ([diff] against the prefab, read through [resolve]).
  ///
  /// What the entries carry to say so: `prefabRef` on each entity made from
  /// a prefab — `instance` (the index of its instance's top entry), `path`,
  /// `parent` (its parent's path, inside the instance), and on the top
  /// `block` (the instance as loaded) and `missing` when its prefab could
  /// not be read (its block is then kept as it was). An entity of the scene
  /// under one inside an instance carries `parentInside`: `instance` and
  /// `path`; it is written under the instance with `parentTarget`.
  ///
  /// Each prefab is made once however many instances place it.
  static List<Map<String, dynamic>> collapseScene(
    List<Map<String, dynamic>> entries,
    PrefabFile? Function(String path) resolve,
  ) {
    final members = <int, List<int>>{};
    for (var i = 0; i < entries.length; i++) {
      if (entries[i]['prefabRef'] case {'instance': final int top}) {
        (members[top] ??= []).add(i);
      }
    }
    // What each prefab makes on its own, by path; [diff] only reads it.
    final plain = <String, List<PrefabNode>?>{};
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < entries.length; i++) {
      final ref = entries[i]['prefabRef'];
      // A member is folded into its instance's top.
      if (ref is Map && ref['instance'] != i) continue;
      final entry = Map<String, dynamic>.of(entries[i])
        ..remove('prefabRef')
        ..remove('parentInside');
      if (entries[i]['parentInside'] case {
        'instance': final int top,
        'path': final String path,
      }) {
        entry
          ..['parentName'] = entries[top]['name']
          ..['parentTarget'] = path;
      }
      if (ref is Map) {
        final loaded = PrefabInstance.fromJson(ref['block'] as Map);
        var block = loaded;
        final made = ref['missing'] != null
            ? null
            : plain.containsKey(loaded.path)
            ? plain[loaded.path]
            : plain[loaded.path] = PrefabExpander.expand(
                PrefabInstance(path: loaded.path),
                resolve,
              );
        if (made != null) {
          block = diff(loaded.path, made, [
            for (final j in members[i]!)
              PrefabNode(
                path: (entries[j]['prefabRef'] as Map)['path'] as String,
                name: entries[j]['name'] as String? ?? '',
                parent: (entries[j]['prefabRef'] as Map)['parent'] as String?,
                enabled: entries[j]['enabled'] != false,
                components: [
                  for (final c in entries[j]['components'] as List? ?? const [])
                    jsonCopy(c as Map),
                ],
              ),
          ]);
        }
        entry
          ..remove('components')
          ..['prefab'] = block.toJson();
      }
      out.add(entry);
    }
    return out;
  }
}

/// Whether two saved values are the same: numbers within a hair of each
/// other (a transform worked out again is not bit for bit what was read),
/// everything else equal.
bool _same(Object? a, Object? b) {
  if (a is num && b is num) {
    final scale = a.abs() > b.abs() ? a.abs() : b.abs();
    return (a - b).abs() <= 1e-6 * (scale > 1 ? scale : 1);
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (!b.containsKey(e.key) || !_same(e.value, b[e.key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_same(a[i], b[i])) return false;
    }
    return true;
  }
  return jsonEncode(a) == jsonEncode(b);
}
