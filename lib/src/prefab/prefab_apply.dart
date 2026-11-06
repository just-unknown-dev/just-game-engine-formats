/// An editor's Apply: what an instance changes, written into its prefab.
library;

import '../foundation/json_reading.dart';
import 'prefab_file.dart';
import 'prefab_instance.dart';

/// Writes what an instance changes into its prefab, so that every instance
/// has it: an editor's Apply.
abstract final class PrefabApply {
  /// [file] with [changes] — an instance of it — made part of it, and
  /// [added] (entities the instance gained, their parents ids of [file])
  /// after its own. A change inside a nested prefab goes into the nested
  /// instance's own changes, in [file]; [resolve] reads nested prefabs
  /// (for the id of a nested one's top). Changes to an entity it no longer
  /// has are passed over.
  static PrefabFile apply(
    PrefabFile file,
    PrefabInstance changes, {
    List<PrefabEntity> added = const [],
    PrefabFile? Function(String path)? resolve,
  }) {
    // Each entity as it will be written, by id, in the file's order.
    final ids = [for (final e in file.entities) e.id];
    final entities = {for (final e in file.entities) e.id: _Editable.of(e)};

    // Where a change to [path] goes: the entity itself, or — inside a
    // nested prefab — that nested instance, at the path within it.
    (_Editable, String?)? find(String path) {
      final slash = path.indexOf('/');
      final head = slash < 0 ? path : path.substring(0, slash);
      final entity = entities[head];
      if (entity == null) return null;
      if (entity.block == null) return slash < 0 ? (entity, null) : null;
      if (slash >= 0) return (entity, path.substring(slash + 1));
      // The nested instance's own top: its id in the nested prefab.
      final nested = resolve?.call(entity.block!.path);
      return nested == null ? null : (entity, nested.root.id);
    }

    final gone = <String>{};
    for (final path in changes.removed) {
      // A bare id is the entity itself, a nested instance too: it goes,
      // with what is under it. Only a path inside a nested prefab goes into
      // that instance's own removals.
      if (!path.contains('/')) {
        if (entities.containsKey(path)) gone.add(path);
        continue;
      }
      final at = find(path);
      if (at == null) continue;
      final (entity, inner) = at;
      if (inner == null) {
        gone.add(entity.id);
      } else {
        entity.removed.add(inner);
      }
    }
    for (final MapEntry(:key, :value) in changes.names.entries) {
      switch (find(key)) {
        case (final e, null):
          e.name = value;
        case (final e, final String inner):
          if (inner == resolve?.call(e.block!.path)?.root.id) {
            e.name = value;
          } else {
            e.names[inner] = value;
          }
        case null:
      }
    }
    for (final MapEntry(:key, :value) in changes.enabled.entries) {
      switch (find(key)) {
        case (final e, null):
          e.enabled = value;
        case (final e, final String inner):
          if (inner == resolve?.call(e.block!.path)?.root.id) {
            e.enabled = value;
          } else {
            e.enabledOf[inner] = value;
          }
        case null:
      }
    }
    for (final MapEntry(:key, :value) in changes.removedComponents.entries) {
      switch (find(key)) {
        case (final e, null):
          e.components.removeWhere((c) => value.contains(c['type']));
        case (final e, final String inner):
          (e.removedComponents[inner] ??= []).addAll(value);
        case null:
      }
    }
    for (final MapEntry(key: target, value: list)
        in changes.addedComponents.entries) {
      final at = find(target);
      for (final value in list) {
        switch (at) {
          case (final e, null):
            e.components
              ..removeWhere((c) => c['type'] == value['type'])
              ..add(jsonCopy(value));
          case (final e, final String inner):
            PrefabInstance.putComponent(
              e.addedComponents[inner] ??= [],
              jsonCopy(value),
            );
          case null:
        }
      }
    }
    for (final o in changes.overrides) {
      switch (find(o.target)) {
        case (final e, null):
          for (final c in e.components) {
            if (c['type'] != o.component) continue;
            final fields = c['fields'];
            (fields is Map<String, dynamic>
                ? fields
                : (c['fields'] = <String, dynamic>{}))[o.field] = copyJsonValue(
              o.value,
            );
          }
        case (final e, final String inner):
          e.overrides
            ..removeWhere(
              (x) =>
                  x.target == inner &&
                  x.component == o.component &&
                  x.field == o.field,
            )
            ..add(
              PrefabOverride(
                target: inner,
                component: o.component,
                field: o.field,
                value: copyJsonValue(o.value),
              ),
            );
        case null:
      }
    }

    // What is gone takes what is under it.
    final kept = <PrefabEntity>[];
    for (final id in ids) {
      final e = entities[id]!;
      if (gone.contains(id) || (e.parent != null && gone.contains(e.parent))) {
        gone.add(id);
        continue;
      }
      kept.add(e.toEntity());
    }
    return PrefabFile(
      name: file.name,
      sceneFormat: file.sceneFormat,
      entities: [
        ...kept,
        for (final e in added)
          if (e.parent == null || !gone.contains(e.parent)) e,
      ],
    );
  }

  /// An id no entity of [file] has, nor any of [taken]: short, of
  /// letters and digits.
  static String newId(PrefabFile? file, Set<String> taken) {
    final used = {...taken, ...?file?.entities.map((e) => e.id)};
    for (var n = used.length + 1; ; n++) {
      final id = 'e${n.toRadixString(36)}';
      if (!used.contains(id)) return id;
    }
  }
}

/// A [PrefabEntity] being changed.
final class _Editable {
  _Editable(
    this.id,
    this.name,
    this.parent,
    this.enabled,
    this.components,
    this.block,
  );

  factory _Editable.of(PrefabEntity e) =>
      _Editable(e.id, e.name, e.parent, e.enabled, [
          for (final c in e.components) jsonCopy(c),
        ], e.prefab)
        ..overrides.addAll(e.prefab?.overrides ?? const [])
        ..removed.addAll(e.prefab?.removed ?? const [])
        ..addedComponents.addAll({
          for (final x
              in (e.prefab?.addedComponents ??
                      const <String, List<Map<String, dynamic>>>{})
                  .entries)
            x.key: [...x.value],
        })
        ..removedComponents.addAll({
          for (final x
              in (e.prefab?.removedComponents ?? const <String, List<String>>{})
                  .entries)
            x.key: [...x.value],
        })
        ..names.addAll(e.prefab?.names ?? const {})
        ..enabledOf.addAll(e.prefab?.enabled ?? const {});

  final String id;
  String name;
  final String? parent;
  bool enabled;
  final List<Map<String, dynamic>> components;
  final PrefabInstance? block;
  final List<PrefabOverride> overrides = [];
  final List<String> removed = [];
  final Map<String, List<Map<String, dynamic>>> addedComponents = {};
  final Map<String, List<String>> removedComponents = {};
  final Map<String, String> names = {};
  final Map<String, bool> enabledOf = {};

  PrefabEntity toEntity() => PrefabEntity(
    id: id,
    name: name,
    parent: parent,
    enabled: enabled,
    components: block == null ? components : const [],
    prefab: block == null
        ? null
        : PrefabInstance(
            path: block!.path,
            overrides: overrides,
            removed: removed,
            addedComponents: addedComponents,
            removedComponents: removedComponents,
            names: names,
            enabled: enabledOf,
          ),
  );
}
