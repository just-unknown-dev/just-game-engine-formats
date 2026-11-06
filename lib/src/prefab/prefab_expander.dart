/// Making prefab instances into the entities they stand for.
library;

import '../foundation/json_reading.dart';
import 'prefab_file.dart';
import 'prefab_instance.dart';
import 'prefab_node.dart';

/// Turns prefab instances into the entities they make: the prefab's own,
/// each nested instance in it made in turn, and the instance's changes
/// applied. Plain JSON in, plain JSON out — the engine, the editor and the
/// command line expand the same way. `PrefabCollapse` works the other way.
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
    return applyChanges(nodes, instance);
  }

  // [file]'s entities as they are in it, its nested instances made.
  static List<PrefabNode> _made(
    PrefabFile file,
    PrefabFile? Function(String path) resolve,
    List<String> holding,
  ) {
    final out = <PrefabNode>[];
    // Nested instances that make nothing, and what is under them.
    final skipped = <String>{};
    for (final e in file.entities) {
      if (e.parent != null && skipped.contains(e.parent)) {
        skipped.add(e.id);
        continue;
      }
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
      // An instance that removes its own top makes nothing: it is gone,
      // with what is under it. (Apply wrote such files before 0.3.0.)
      if (nested.isEmpty) {
        skipped.add(e.id);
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
  static List<PrefabNode> applyChanges(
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
    for (final MapEntry(:key, :value) in instance.addedComponents.entries) {
      final node = byPath[key];
      if (node == null) continue;
      for (final added in value) {
        node.components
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
      map[o.field] = copyJsonValue(o.value);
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
  /// pass through as they are. `PrefabCollapse.collapseScene` folds them
  /// back.
  ///
  /// Each prefab is made once however many instances place it; each
  /// instance gets copies.
  static List<Map<String, dynamic>> expandScene(
    List<Map<String, dynamic>> entries,
    PrefabFile? Function(String path) resolve,
  ) {
    // What each prefab makes on its own, by path.
    final plain = <String, List<PrefabNode>?>{};
    final out = <Map<String, dynamic>>[];
    for (final entry in entries) {
      final block = entry['prefab'];
      if (block is! Map) {
        out.add(entry);
        continue;
      }
      final instance = PrefabInstance.fromJson(block);
      final at = out.length;
      final made = plain.containsKey(instance.path)
          ? plain[instance.path]
          : plain[instance.path] = expand(
              PrefabInstance(path: instance.path),
              resolve,
            );
      final nodes = made == null
          ? null
          : applyChanges([for (final n in made) n.copy()], instance);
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
      final home = made?.firstOrNull?.componentOf('TransformComponent');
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
