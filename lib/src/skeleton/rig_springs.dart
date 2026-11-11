/// Spring bones in a rig: runs of bones that swing on their own, and the
/// shapes they are kept out of.
library;

/// A run of bones that swings on its own — hair, a tail, a cape's edge —
/// pulled back toward where the clips put it, by gravity, and kept out of
/// the rig's colliders: VRM's spring bones.
///
/// Every bone from [start] down to [end] swings, its child showing where
/// it points; [end] itself only marks the tip.
final class RigSpring {
  /// The spring [name] from [start] down to [end].
  const RigSpring({
    required this.name,
    required this.start,
    this.end = '',
    this.stiffness = 1,
    this.drag = 0.4,
    this.gravity = 0,
    this.radius = 0.02,
  });

  /// What it is called: a spring bones component names the ones it runs.
  final String name;

  /// Its first bone: it swings from where the clips put it.
  final String start;

  /// Its tip, at or below [start]; empty for the end of [start]'s line of
  /// only children.
  final String end;

  /// How hard each bone is pulled back toward where the clips put it
  /// (VRM's stiffness): 0 hangs loose, 4 is stiff.
  final double stiffness;

  /// How much of its swing each bone loses each step, 0–1.
  final double drag;

  /// How hard it is pulled down (VRM's gravity power).
  final double gravity;

  /// How far each bone keeps from colliders, metres (VRM's hit radius).
  final double radius;

  /// Reads [toJson]'s shape.
  factory RigSpring.fromJson(Map<String, dynamic> json) {
    double number(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    return RigSpring(
      name: json['name'] as String? ?? '',
      start: json['start'] as String? ?? '',
      end: json['end'] as String? ?? '',
      stiffness: number('stiffness', 1),
      drag: number('drag', 0.4),
      gravity: number('gravity', 0),
      radius: number('radius', 0.02),
    );
  }

  /// This spring as JSON: `name` and `start`, the rest when not the
  /// default.
  Map<String, dynamic> toJson() => {
    'name': name,
    'start': start,
    if (end.isNotEmpty) 'end': end,
    if (stiffness != 1) 'stiffness': stiffness,
    if (drag != 0.4) 'drag': drag,
    if (gravity != 0) 'gravity': gravity,
    if (radius != 0.02) 'radius': radius,
  };

  /// A copy with the given fields replaced.
  RigSpring copyWith({
    String? name,
    String? start,
    String? end,
    double? stiffness,
    double? drag,
    double? gravity,
    double? radius,
  }) => RigSpring(
    name: name ?? this.name,
    start: start ?? this.start,
    end: end ?? this.end,
    stiffness: stiffness ?? this.stiffness,
    drag: drag ?? this.drag,
    gravity: gravity ?? this.gravity,
    radius: radius ?? this.radius,
  );

  @override
  bool operator ==(Object other) =>
      other is RigSpring &&
      other.name == name &&
      other.start == start &&
      other.end == end &&
      other.stiffness == stiffness &&
      other.drag == drag &&
      other.gravity == gravity &&
      other.radius == radius;

  @override
  int get hashCode =>
      Object.hash(name, start, end, stiffness, drag, gravity, radius);
}

/// A ball on a bone — or, with a [tail], a capsule — that spring bones are
/// kept out of: a head under hair, legs under a skirt.
final class RigCollider {
  /// A ball of [radius] at [offset] in [bone]'s space; a capsule to [tail]
  /// when set.
  const RigCollider({
    required this.bone,
    this.offset = (0.0, 0.0, 0.0),
    this.radius = 0.1,
    this.tail,
  });

  /// The bone it moves with, by name.
  final String bone;

  /// Its centre in [bone]'s own space, in the model's units.
  final (double, double, double) offset;

  /// How big it is, in the model's units.
  final double radius;

  /// A capsule's other end in [bone]'s space; null for a ball.
  final (double, double, double)? tail;

  /// Reads [toJson]'s shape.
  factory RigCollider.fromJson(Map<String, dynamic> json) {
    (double, double, double)? vector(Object? v) {
      if (v is! List || v.length != 3 || v.any((e) => e is! num)) return null;
      return (
        (v[0] as num).toDouble(),
        (v[1] as num).toDouble(),
        (v[2] as num).toDouble(),
      );
    }

    return RigCollider(
      bone: json['bone'] as String? ?? '',
      offset: vector(json['offset']) ?? (0.0, 0.0, 0.0),
      radius: (json['radius'] as num?)?.toDouble() ?? 0.1,
      tail: vector(json['tail']),
    );
  }

  /// This collider as JSON: `bone` and `radius`, `offset` when not the
  /// bone's own place, `tail` for a capsule.
  Map<String, dynamic> toJson() {
    List<double> list((double, double, double) v) => [v.$1, v.$2, v.$3];
    return {
      'bone': bone,
      if (offset != (0.0, 0.0, 0.0)) 'offset': list(offset),
      'radius': radius,
      if (tail case final t?) 'tail': list(t),
    };
  }

  /// A copy with the given fields replaced; [clearTail] makes a ball.
  RigCollider copyWith({
    String? bone,
    (double, double, double)? offset,
    double? radius,
    (double, double, double)? tail,
    bool clearTail = false,
  }) => RigCollider(
    bone: bone ?? this.bone,
    offset: offset ?? this.offset,
    radius: radius ?? this.radius,
    tail: clearTail ? null : tail ?? this.tail,
  );

  @override
  bool operator ==(Object other) =>
      other is RigCollider &&
      other.bone == bone &&
      other.offset == offset &&
      other.radius == radius &&
      other.tail == tail;

  @override
  int get hashCode => Object.hash(bone, offset, radius, tail);
}
