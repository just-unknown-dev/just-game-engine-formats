/// One entity a prefab instance makes.
library;

import '../foundation/json_reading.dart';

/// One entity a prefab instance makes: where it is in the prefab ([path],
/// a path of ids), its name and switch, the entity it is under ([parent],
/// a path too; null at the top) and its components as saved — copies, to
/// change freely.
final class PrefabNode {
  /// The entity at [path], called [name], under [parent] (none at the top),
  /// switched on unless [enabled] says, with [components]; or standing for
  /// the prefab at [missing], which could not be read.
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

  /// A copy, its components copied too, to change apart from this one.
  PrefabNode copy() => PrefabNode(
    path: path,
    name: name,
    parent: parent,
    enabled: enabled,
    components: [for (final c in components) jsonCopy(c)],
    missing: missing,
  );
}
