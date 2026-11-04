import 'dart:convert';

import '../foundation/json_reading.dart';
import 'prefab_file.dart';

/// One entity a prefab instance makes: where it is in the prefab ([path],
/// a path of ids), its name and switch, the entity it is under ([parent],
/// a path too; null at the top) and its components as saved — copies, to
/// change freely.
final class PrefabNode {
  PrefabNode({
    required this.path,
    required this.name,
    this.parent,
    this.enabled = true,
    required this.components,
    this.missing,
  });

  /// Where it is in the prefab: `b7`, or `c3/x9` inside the nested `c3`.
  final String path;

  /// Its name.
  String name;

  /// The path of the entity it is under; null at the top.
  final String? parent;

  /// Whether it is switched on.
  bool enabled;

  /// Its components, `{type, fields}`.
  final List<Map<String, dynamic>> components;

  /// When it stands for a prefab that could not be read: that prefab's path.
  /// It has no components; what it was is kept by whoever saved it.
  final String? missing;

  /// Its component of [type], or null.
  Map<String, dynamic>? componentOf(String type) {
    for (final c in components) {
      if (c['type'] == type) return c;
    }
    return null;
  }
}

/// Turns prefab instances into the entities they make: the prefab's own,
/// each nested instance in it made in turn, and the instance's changes
/// applied. Plain JSON in, plain JSON out — the engine, the editor and the
/// command line expand the same way.
abstract final class PrefabExpander {
  /// The entities [instance] makes, parents first, the top one first:
  /// prefab files read through [resolve] (null for one that cannot be
  /// read). Null when [instance]'s own prefab cannot be read.
  ///
  /// A change to an entity the prefab no longer has is passed over. Throws
  /// a [FormatException] for a prefab that holds itself, however deep.
  static List<PrefabNode>? expand(
    PrefabInstance instance,
    PrefabFile? Function(String path) resolve,
  ) => _expand(instance, resolve, <String>[]);

  static List<PrefabNode>? _expand(
    PrefabInstance instance,
    PrefabFile? Function(String path) resolve,
    List<String> holding,
  ) {
    if (holding.contains(instance.path)) {
      throw FormatException(
        'The prefab ${instance.path} holds itself: '
        '${[...holding, instance.path].join(' > ')}.',
      );
    }
    final file = resolve(instance.path);
    if (file == null) return null;
    holding.add(instance.path);
    final List<PrefabNode> nodes;
    try {
      nodes = _made(file, resolve, holding);
    } finally {
      holding.removeLast();
    }
    return apply(nodes, instance);
  }

  // [file]'s entities as they are in it, its nested instances made.
  static List<PrefabNode> _made(
    PrefabFile file,
    PrefabFile? Function(String path) resolve,
    List<String> holding,
  ) {
    final out = <PrefabNode>[];
    for (final e in file.entities) {
      final block = e.prefab;
      if (block == null) {
        out.add(
          PrefabNode(
            path: e.id,
            name: e.name,
            parent: e.parent,
            enabled: e.enabled,
            components: [for (final c in e.components) jsonCopy(c)],
          ),
        );
        continue;
      }
      final nested = _expand(block, resolve, holding);
      if (nested == null) {
        out.add(
          PrefabNode(
            path: e.id,
            name: e.name,
            parent: e.parent,
            enabled: e.enabled,
            components: [],
            missing: block.path,
          ),
        );
        continue;
      }
      final top = nested.first.path;
      for (final n in nested) {
        final isTop = n.parent == null;
        out.add(
          PrefabNode(
            path: isTop ? e.id : '${e.id}/${n.path}',
            name: isTop ? e.name : n.name,
            parent: isTop
                ? e.parent
                : (n.parent == top ? e.id : '${e.id}/${n.parent}'),
            enabled: isTop ? e.enabled : n.enabled,
            components: n.components,
            missing: n.missing,
          ),
        );
      }
    }
    return out;
  }

  /// [nodes] — what a prefab makes on its own — with [instance]'s changes:
  /// entities removed (and what is under them), renamed, switched, their
  /// components taken off, added and their fields changed. Changes [nodes]
  /// in place; gives what is left.
  static List<PrefabNode> apply(
    List<PrefabNode> nodes,
    PrefabInstance instance,
  ) {
    final gone = <String>{...instance.removed};
    final kept = <PrefabNode>[];
    for (final n in nodes) {
      final parent = n.parent;
      if (gone.contains(n.path) || (parent != null && gone.contains(parent))) {
        gone.add(n.path);
        continue;
      }
      kept.add(n);
    }
    final byPath = {for (final n in kept) n.path: n};
    for (final MapEntry(:key, :value) in instance.names.entries) {
      byPath[key]?.name = value;
    }
    for (final MapEntry(:key, :value) in instance.enabled.entries) {
      byPath[key]?.enabled = value;
    }
    for (final MapEntry(:key, :value) in instance.removedComponents.entries) {
      byPath[key]?.components.removeWhere((c) => value.contains(c['type']));
    }
    for (final n in kept) {
      for (final added in instance.added(n.path)) {
        n.components
          ..removeWhere((c) => c['type'] == added['type'])
          ..add(jsonCopy(added));
      }
    }
    for (final o in instance.overrides) {
      final component = byPath[o.target]?.componentOf(o.component);
      if (component == null) continue;
      final fields = component['fields'];
      final map = fields is Map<String, dynamic>
          ? fields
          : (component['fields'] = <String, dynamic>{});
      map[o.field] = _copy(o.value);
    }
    return kept;
  }

  /// A scene's [entries] (its `entities`, in the current format) with each
  /// prefab instance — an entry holding a `prefab` block — replaced by the
  /// entries it makes, read through [resolve].
  ///
  /// The instance's top entity keeps the entry's name, parent and switch.
  /// What it makes besides is under it by `parentIndex` (the index of its
  /// parent in what this gives) rather than by name, which other entities
  /// may share. Every entry made from a prefab carries `prefabRef`:
  /// `instance` (the index of its instance's top entry) and `path`; the
  /// top one also `block` (the instance as saved), `home` (its transform
  /// in the prefab, before the instance moved it: everything inside is
  /// placed against it, then follows it to where the instance is) and,
  /// when its prefab could not be read, `missing`. Entries of the scene
  /// pass through as they are.
  static List<Map<String, dynamic>> expandScene(
    List<Map<String, dynamic>> entries,
    PrefabFile? Function(String path) resolve,
  ) {
    final out = <Map<String, dynamic>>[];
    for (final entry in entries) {
      final block = entry['prefab'];
      if (block is! Map) {
        out.add(entry);
        continue;
      }
      final instance = PrefabInstance.fromJson(block);
      final at = out.length;
      final nodes = expand(instance, resolve);
      if (nodes == null || nodes.isEmpty) {
        out.add({
          'name': entry['name'],
          'parentName': entry['parentName'],
          if (entry['parentTarget'] != null)
            'parentTarget': entry['parentTarget'],
          if (entry['enabled'] == false) 'enabled': false,
          'components': <Object?>[],
          'prefabRef': {
            'instance': at,
            'path': '',
            'block': jsonCopy(block),
            'missing': instance.path,
          },
        });
        continue;
      }
      final home = expand(
        PrefabInstance(path: instance.path),
        resolve,
      )?.first.componentOf('TransformComponent');
      final index = <String, int>{};
      for (final n in nodes) {
        index[n.path] = out.length;
        final top = n.parent == null;
        out.add({
          'name': top ? entry['name'] : n.name,
          if (top) 'parentName': entry['parentName'],
          if (top && entry['parentTarget'] != null)
            'parentTarget': entry['parentTarget'],
          if (!top && index[n.parent] != null) 'parentIndex': index[n.parent],
          if (top ? entry['enabled'] == false : !n.enabled) 'enabled': false,
          'components': n.components,
          'prefabRef': {
            'instance': at,
            'path': n.path,
            if (top) 'block': jsonCopy(block),
            if (top && home != null) 'home': jsonCopy(home),
            if (n.missing != null) 'missing': n.missing,
          },
        });
      }
    }
    return out;
  }

  /// The inverse of [expandScene]: a scene's entries, one per entity in
  /// tree order, with each instance's entries folded back into one — its
  /// top's name, parent and switch, and a `prefab` block of what it changes
  /// now ([PrefabCollapse.diff] against the prefab, read through
  /// [resolve]).
  ///
  /// What the entries carry to say so: `prefabRef` on each entity made from
  /// a prefab — `instance` (the index of its instance's top entry), `path`,
  /// `parent` (its parent's path, inside the instance), and on the top
  /// `block` (the instance as loaded) and `missing` when its prefab could
  /// not be read (its block is then kept as it was). An entity of the scene
  /// under one inside an instance carries `parentInside`: `instance` and
  /// `path`; it is written under the instance with `parentTarget`.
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
        final made = ref['missing'] == null
            ? expand(PrefabInstance(path: loaded.path), resolve)
            : null;
        if (made != null) {
          block = PrefabCollapse.diff(loaded.path, made, [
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

  /// Every prefab file [entries] (a scene's, or a prefab's own instances)
  /// names directly; what those name in turn is found as each is read.
  static Set<String> pathsIn(Iterable<Map<String, dynamic>> entries) => {
    for (final e in entries)
      if (e['prefab'] case final Map block)
        if (block['path'] case final String path) path,
  };

  /// Every prefab [file] names directly.
  static Set<String> pathsInPrefab(PrefabFile file) => {
    for (final e in file.entities)
      if (e.prefab case final block?) block.path,
  };
}

/// Works out what an instance changes, from its entities as they are now
/// against what its prefab makes on its own: what an editor saves.
abstract final class PrefabCollapse {
  /// The components that link entities into a tree — saved with each
  /// entity, made again from where it stands in the prefab — never a
  /// change.
  static const Set<String> links = {'ParentComponent', 'ChildrenComponent'};

  /// The instance of the prefab at [path] whose entities, by their paths,
  /// are [current], made from [made] (the prefab's own, from
  /// [PrefabExpander.expand] of a plain instance).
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
    final added = <String, Map<String, dynamic>>{};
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
          added[PrefabInstance.addedKey(m.path, type)] = jsonCopy(c);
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
                value: _copy(value),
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

Object? _copy(Object? value) => switch (value) {
  Map() => jsonCopy(value),
  List() => [for (final v in value) _copy(v)],
  _ => value,
};
