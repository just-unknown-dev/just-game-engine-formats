/// 2-D skeletons (`.skeleton2d.json`): bones, slots, skins of parts,
/// groups, IK, mirror pairs and clips — a 2-D character as data.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import '../skeleton/mirror_names.dart';

/// How a slot's picture mixes with what is under it.
enum Slot2DBlend {
  /// Over it.
  normal,

  /// Added to it: a glow.
  additive,

  /// Times it: a shade.
  multiply,

  /// Lightened by it.
  screen,
}

/// One bone: where it sits under its parent (or the skeleton's root) in
/// the setup pose — the pose with no clip — and how long it is.
///
/// Rotation is in degrees, clockwise on screen, as the engine's 2-D angles
/// turn; +Y points down, as its 2-D world does. X is along the bone.
final class Bone2D {
  /// A bone called [name] under [parent] (empty for a root).
  const Bone2D({
    required this.name,
    this.parent = '',
    this.x = 0,
    this.y = 0,
    this.rotation = 0,
    this.scaleX = 1,
    this.scaleY = 1,
    this.shearX = 0,
    this.shearY = 0,
    this.length = 0,
  });

  /// What clips, slots and IK call it.
  final String name;

  /// The bone it hangs from; empty for a root.
  final String parent;

  /// Where it sits under its parent, in pixels.
  final double x, y;

  /// Its turn under its parent, degrees.
  final double rotation;

  /// How it is stretched along its own axes.
  final double scaleX, scaleY;

  /// How it is skewed, degrees.
  final double shearX, shearY;

  /// How long it is drawn in an editor, pixels; where a child often sits.
  final double length;

  /// Reads [toJson]'s shape.
  factory Bone2D.fromJson(Map<String, dynamic> json) {
    double n(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    return Bone2D(
      name: json['name'] as String? ?? '',
      parent: json['parent'] as String? ?? '',
      x: n('x', 0),
      y: n('y', 0),
      rotation: n('rotation', 0),
      scaleX: n('scaleX', 1),
      scaleY: n('scaleY', 1),
      shearX: n('shearX', 0),
      shearY: n('shearY', 0),
      length: n('length', 0),
    );
  }

  /// This bone as JSON: `name`, the rest when not the default.
  Map<String, dynamic> toJson() => {
    'name': name,
    if (parent.isNotEmpty) 'parent': parent,
    if (x != 0) 'x': x,
    if (y != 0) 'y': y,
    if (rotation != 0) 'rotation': rotation,
    if (scaleX != 1) 'scaleX': scaleX,
    if (scaleY != 1) 'scaleY': scaleY,
    if (shearX != 0) 'shearX': shearX,
    if (shearY != 0) 'shearY': shearY,
    if (length != 0) 'length': length,
  };

  /// A copy with the given fields replaced.
  Bone2D copyWith({
    String? name,
    String? parent,
    double? x,
    double? y,
    double? rotation,
    double? scaleX,
    double? scaleY,
    double? shearX,
    double? shearY,
    double? length,
  }) => Bone2D(
    name: name ?? this.name,
    parent: parent ?? this.parent,
    x: x ?? this.x,
    y: y ?? this.y,
    rotation: rotation ?? this.rotation,
    scaleX: scaleX ?? this.scaleX,
    scaleY: scaleY ?? this.scaleY,
    shearX: shearX ?? this.shearX,
    shearY: shearY ?? this.shearY,
    length: length ?? this.length,
  );
}

/// A place a picture is drawn: on a [bone], in draw order (the skeleton's
/// slots, first drawn first), showing one of its attachments at a time.
final class Slot2D {
  /// A slot called [name] on [bone], showing [attachment] in the setup
  /// pose (empty for nothing).
  const Slot2D({
    required this.name,
    required this.bone,
    this.attachment = '',
    this.color = 0xFFFFFFFF,
    this.blend = Slot2DBlend.normal,
  });

  /// What skins and clips call it.
  final String name;

  /// The bone it moves with.
  final String bone;

  /// The attachment shown in the setup pose; empty for none.
  final String attachment;

  /// A tint, ARGB.
  final int color;

  /// How it mixes with what is under it.
  final Slot2DBlend blend;

  /// Reads [toJson]'s shape.
  factory Slot2D.fromJson(Map<String, dynamic> json) => Slot2D(
    name: json['name'] as String? ?? '',
    bone: json['bone'] as String? ?? '',
    attachment: json['attachment'] as String? ?? '',
    color: (json['color'] as num?)?.toInt() ?? 0xFFFFFFFF,
    blend:
        Slot2DBlend.values.asNameMap()[json['blend'] as String? ?? ''] ??
        Slot2DBlend.normal,
  );

  /// This slot as JSON.
  Map<String, dynamic> toJson() => {
    'name': name,
    'bone': bone,
    if (attachment.isNotEmpty) 'attachment': attachment,
    if (color != 0xFFFFFFFF) 'color': color,
    if (blend != Slot2DBlend.normal) 'blend': blend.name,
  };

  /// A copy with the given fields replaced.
  Slot2D copyWith({
    String? name,
    String? bone,
    String? attachment,
    int? color,
    Slot2DBlend? blend,
  }) => Slot2D(
    name: name ?? this.name,
    bone: bone ?? this.bone,
    attachment: attachment ?? this.attachment,
    color: color ?? this.color,
    blend: blend ?? this.blend,
  );
}

/// What an attachment is.
enum Attachment2DKind {
  /// An atlas region's rectangle, stiff on its bone.
  region,

  /// An atlas region cut into triangles whose points bones move: a part
  /// that bends.
  mesh,

  /// An outline nothing draws: a hitbox the game reads.
  box,
}

/// One bone's hold on a mesh point: where the point is in [bone]'s own
/// space (its setup pose), and how much of the point's place it gives.
final class VertexWeight2D {
  /// [bone] holds the point at ([x], [y]) by [weight].
  const VertexWeight2D({
    required this.bone,
    required this.x,
    required this.y,
    required this.weight,
  });

  /// The bone, by name.
  final String bone;

  /// The point in the bone.
  final double x, y;

  /// How much, 0–1; a point's weights add up to 1.
  final double weight;

  /// This weight on [bone] instead.
  VertexWeight2D withBone(String bone) =>
      VertexWeight2D(bone: bone, x: x, y: y, weight: weight);

  @override
  bool operator ==(Object other) =>
      other is VertexWeight2D &&
      other.bone == bone &&
      other.x == x &&
      other.y == y &&
      other.weight == weight;

  @override
  int get hashCode => Object.hash(bone, x, y, weight);
}

/// A picture a slot can show, or a shape it holds:
///
/// - a [Attachment2DKind.region]: a rectangle of an atlas region, placed in
///   its slot's bone ([x], [y], [rotation], scales, size) — or a flip-book
///   of regions ([sequence], [fps]) in turn;
/// - a [Attachment2DKind.mesh]: the region cut into [triangles] whose
///   points either sit in the slot's bone ([vertices]) or are held by bones
///   ([weights], a list a point) — a part that bends; [uvs] place each
///   point on the region's picture;
/// - a [Attachment2DKind.box]: an outline ([vertices]) in the slot's bone,
///   drawn by nothing — a hitbox.
final class Attachment2D {
  /// [image] (an atlas region's name) drawn [width] × [height] pixels,
  /// centred at ([x], [y]) in the bone, turned by [rotation] degrees — or a
  /// mesh or a box ([kind]).
  const Attachment2D({
    this.kind = Attachment2DKind.region,
    this.image = '',
    this.x = 0,
    this.y = 0,
    this.rotation = 0,
    this.scaleX = 1,
    this.scaleY = 1,
    this.width = 0,
    this.height = 0,
    this.vertices = const [],
    this.weights = const [],
    this.uvs = const [],
    this.triangles = const [],
    this.hull = 0,
    this.sequence = const [],
    this.fps = 12,
  });

  /// What it is.
  final Attachment2DKind kind;

  /// The atlas region drawn (a region or a mesh).
  final String image;

  /// A region's centre in its bone.
  final double x, y;

  /// A region's turn in its bone, degrees.
  final double rotation;

  /// How a region is stretched.
  final double scaleX, scaleY;

  /// A region's size, pixels; 0 for the region's own.
  final double width, height;

  /// A mesh's points in its slot's bone, x y pairs (when no [weights]); a
  /// box's outline.
  final List<double> vertices;

  /// A mesh's points, each held by bones; empty when the points sit in the
  /// slot's bone ([vertices]).
  final List<List<VertexWeight2D>> weights;

  /// A mesh's points on its region's picture, u v pairs, 0–1 across the
  /// region's whole (untrimmed) size.
  final List<double> uvs;

  /// A mesh's triangles, three point indices each.
  final List<int> triangles;

  /// How many first points of a mesh are its outline, in order round it.
  final int hull;

  /// Atlas regions shown in turn instead of [image], [fps] a second, round
  /// and round: a flip-book (a flame, a blink). Empty for [image] alone.
  final List<String> sequence;

  /// How fast [sequence] turns, frames a second.
  final double fps;

  /// The region shown [seconds] into a flip-book ([image] when it is
  /// none).
  String imageAt(double seconds) {
    if (sequence.isEmpty) return image;
    final frame = fps <= 0 ? 0 : (seconds * fps).floor();
    return sequence[frame % sequence.length];
  }

  /// Whether it is a mesh.
  bool get isMesh => kind == Attachment2DKind.mesh;

  /// Whether a mesh's points are held by bones.
  bool get isWeighted => weights.isNotEmpty;

  /// How many points a mesh or a box has.
  int get pointCount => isWeighted ? weights.length : vertices.length ~/ 2;

  /// This attachment with the given fields changed.
  Attachment2D copyWith({
    Attachment2DKind? kind,
    String? image,
    double? x,
    double? y,
    double? rotation,
    double? scaleX,
    double? scaleY,
    double? width,
    double? height,
    List<double>? vertices,
    List<List<VertexWeight2D>>? weights,
    List<double>? uvs,
    List<int>? triangles,
    int? hull,
    List<String>? sequence,
    double? fps,
  }) => Attachment2D(
    kind: kind ?? this.kind,
    image: image ?? this.image,
    x: x ?? this.x,
    y: y ?? this.y,
    rotation: rotation ?? this.rotation,
    scaleX: scaleX ?? this.scaleX,
    scaleY: scaleY ?? this.scaleY,
    width: width ?? this.width,
    height: height ?? this.height,
    vertices: vertices ?? this.vertices,
    weights: weights ?? this.weights,
    uvs: uvs ?? this.uvs,
    triangles: triangles ?? this.triangles,
    hull: hull ?? this.hull,
    sequence: sequence ?? this.sequence,
    fps: fps ?? this.fps,
  );

  /// This attachment with every bone [from] its weights name called [to].
  Attachment2D renameBone(String from, String to) => weights.isEmpty
      ? this
      : copyWith(
          weights: [
            for (final point in weights)
              [for (final w in point) w.bone == from ? w.withBone(to) : w],
          ],
        );

  /// What is wrong with it, in words, [where] saying which it is; [bones]
  /// are the skeleton's bones.
  List<String> problems(String where, Set<String> bones) {
    final out = <String>[];
    switch (kind) {
      case Attachment2DKind.region:
        if (image.isEmpty && sequence.isEmpty) {
          out.add('$where shows no image.');
        }
        if (sequence.any((s) => s.isEmpty)) {
          out.add('$where has a flip-book frame with no image.');
        }
      case Attachment2DKind.box:
        if (vertices.length < 6 || vertices.length.isOdd) {
          out.add('$where needs an outline of three points or more.');
        }
      case Attachment2DKind.mesh:
        final n = pointCount;
        if (image.isEmpty) out.add('$where shows no image.');
        if (n < 3) out.add('$where needs three points or more.');
        if (!isWeighted && vertices.length.isOdd) {
          out.add('$where has an odd count of point coordinates.');
        }
        if (uvs.length != n * 2) {
          out.add(
            '$where places ${uvs.length ~/ 2} points on its picture, '
            'not its $n.',
          );
        }
        if (triangles.length % 3 != 0 ||
            triangles.any((i) => i < 0 || i >= n)) {
          out.add('$where has a triangle naming no point.');
        }
        if (hull > n) out.add('$where has an outline longer than its points.');
        for (var i = 0; i < weights.length; i++) {
          final point = weights[i];
          if (point.isEmpty) {
            out.add('$where: point $i is held by no bone.');
            continue;
          }
          var sum = 0.0;
          for (final w in point) {
            sum += w.weight;
            if (!bones.contains(w.bone)) {
              out.add(
                '$where: point $i is held by "${w.bone}", which is '
                'no bone.',
              );
            }
          }
          if ((sum - 1).abs() > 0.01) {
            out.add(
              '$where: point $i\'s weights add up to '
              '${sum.toStringAsFixed(2)}, not 1.',
            );
          }
        }
    }
    return out;
  }

  /// Reads [toJson]'s shape.
  factory Attachment2D.fromJson(Map<String, dynamic> json) {
    double n(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    List<double> numbers(String key) => [
      for (final v in (json[key] as List?) ?? const [])
        (v as num?)?.toDouble() ?? 0,
    ];
    return Attachment2D(
      kind: switch (json['type']) {
        'mesh' => Attachment2DKind.mesh,
        'box' => Attachment2DKind.box,
        _ => Attachment2DKind.region,
      },
      image: json['image'] as String? ?? '',
      x: n('x', 0),
      y: n('y', 0),
      rotation: n('rotation', 0),
      scaleX: n('scaleX', 1),
      scaleY: n('scaleY', 1),
      width: n('width', 0),
      height: n('height', 0),
      vertices: numbers('vertices'),
      weights: [
        for (final point in (json['weights'] as List?) ?? const [])
          if (point is List)
            [
              // Four values a bone: name, x, y, weight.
              for (var i = 0; i + 3 < point.length; i += 4)
                VertexWeight2D(
                  bone: '${point[i]}',
                  x: (point[i + 1] as num?)?.toDouble() ?? 0,
                  y: (point[i + 2] as num?)?.toDouble() ?? 0,
                  weight: (point[i + 3] as num?)?.toDouble() ?? 0,
                ),
            ],
      ],
      uvs: numbers('uvs'),
      triangles: [
        for (final v in (json['triangles'] as List?) ?? const [])
          (v as num?)?.toInt() ?? 0,
      ],
      hull: (json['hull'] as num?)?.toInt() ?? 0,
      sequence: [for (final s in (json['sequence'] as List?) ?? const []) '$s'],
      fps: (json['fps'] as num?)?.toDouble() ?? 12,
    );
  }

  /// This attachment as JSON.
  Map<String, dynamic> toJson() => {
    if (kind != Attachment2DKind.region) 'type': kind.name,
    if (image.isNotEmpty || kind == Attachment2DKind.region) 'image': image,
    if (x != 0) 'x': x,
    if (y != 0) 'y': y,
    if (rotation != 0) 'rotation': rotation,
    if (scaleX != 1) 'scaleX': scaleX,
    if (scaleY != 1) 'scaleY': scaleY,
    if (width != 0) 'width': width,
    if (height != 0) 'height': height,
    if (vertices.isNotEmpty) 'vertices': vertices,
    if (weights.isNotEmpty)
      'weights': [
        for (final point in weights)
          [
            for (final w in point) ...[w.bone, w.x, w.y, w.weight],
          ],
      ],
    if (uvs.isNotEmpty) 'uvs': uvs,
    if (triangles.isNotEmpty) 'triangles': triangles,
    if (hull != 0) 'hull': hull,
    if (sequence.isNotEmpty) 'sequence': sequence,
    if (sequence.isNotEmpty && fps != 12) 'fps': fps,
  };
}

/// A set of attachments, by slot then by name: a costume. A skeleton's
/// first skin is its default; another skin's attachment stands in for the
/// default's of the same slot and name.
final class Skin2D {
  /// A skin called [name].
  const Skin2D({required this.name, this.attachments = const {}});

  /// What a skeleton component picks it by.
  final String name;

  /// Slot → attachment name → attachment.
  final Map<String, Map<String, Attachment2D>> attachments;

  /// Reads [toJson]'s shape.
  factory Skin2D.fromJson(Map<String, dynamic> json) => Skin2D(
    name: json['name'] as String? ?? '',
    attachments: {
      for (final slot in ((json['attachments'] as Map?) ?? const {}).entries)
        if (slot.value is Map)
          '${slot.key}': {
            for (final a in (slot.value as Map).entries)
              if (a.value is Map)
                '${a.key}': Attachment2D.fromJson(
                  (a.value as Map).cast<String, dynamic>(),
                ),
          },
    },
  );

  /// This skin as JSON.
  Map<String, dynamic> toJson() => {
    'name': name,
    'attachments': {
      for (final slot in attachments.entries)
        slot.key: {for (final a in slot.value.entries) a.key: a.value.toJson()},
    },
  };
}

/// An IK constraint: one bone (aiming) or two (a limb bending), reaching
/// for a [target] bone.
final class Ik2DConstraint {
  /// [bones] (one or two, parent first) reaching for [target].
  const Ik2DConstraint({
    required this.name,
    required this.bones,
    required this.target,
    this.bendPositive = true,
    this.mix = 1,
  });

  /// What clips key its mix by.
  final String name;

  /// The bones it turns, parent first.
  final List<String> bones;

  /// The bone they reach for.
  final String target;

  /// Which way a two-bone limb bends.
  final bool bendPositive;

  /// How much it has its way, 0–1.
  final double mix;

  /// Reads [toJson]'s shape.
  factory Ik2DConstraint.fromJson(Map<String, dynamic> json) => Ik2DConstraint(
    name: json['name'] as String? ?? '',
    bones: [
      for (final b in (json['bones'] as List?) ?? const [])
        if (b is String) b,
    ],
    target: json['target'] as String? ?? '',
    bendPositive: json['bendPositive'] as bool? ?? true,
    mix: (json['mix'] as num?)?.toDouble() ?? 1,
  );

  /// A copy with the given fields replaced.
  Ik2DConstraint copyWith({
    String? name,
    List<String>? bones,
    String? target,
    bool? bendPositive,
    double? mix,
  }) => Ik2DConstraint(
    name: name ?? this.name,
    bones: bones ?? this.bones,
    target: target ?? this.target,
    bendPositive: bendPositive ?? this.bendPositive,
    mix: mix ?? this.mix,
  );

  /// This constraint as JSON.
  Map<String, dynamic> toJson() => {
    'name': name,
    'bones': bones,
    'target': target,
    if (!bendPositive) 'bendPositive': false,
    if (mix != 1) 'mix': mix,
  };
}

/// How a key eases to the next.
enum Key2DCurve {
  /// In a straight line.
  linear,

  /// Held, then a jump.
  stepped,

  /// Along a cubic Bézier ([Key2D.c1x] … [Key2D.c2y], 0–1 in time and
  /// value), as Spine's and DragonBones' curves are.
  bezier,
}

/// One key of a clip's timeline: a [value] at a [time], eased to the next.
final class Key2D {
  /// [value] at [time] seconds.
  const Key2D(
    this.time,
    this.value, {
    this.curve = Key2DCurve.linear,
    this.c1x = 0.25,
    this.c1y = 0,
    this.c2x = 0.75,
    this.c2y = 1,
  });

  /// When, seconds into the clip.
  final double time;

  /// What: degrees, pixels or a factor, as its timeline says.
  final double value;

  /// How it eases to the next key.
  final Key2DCurve curve;

  /// A [Key2DCurve.bezier]'s control points.
  final double c1x, c1y, c2x, c2y;

  /// Reads `[time, value]`, or `[time, value, "stepped"]`, or `[time,
  /// value, c1x, c1y, c2x, c2y]`.
  factory Key2D.fromJson(Object? json) {
    if (json is! List || json.length < 2) {
      throw const FormatException('A key is [time, value, …].');
    }
    double at(int i) => (json[i] as num).toDouble();
    if (json.length == 3 && json[2] == 'stepped') {
      return Key2D(at(0), at(1), curve: Key2DCurve.stepped);
    }
    if (json.length >= 6) {
      return Key2D(
        at(0),
        at(1),
        curve: Key2DCurve.bezier,
        c1x: at(2),
        c1y: at(3),
        c2x: at(4),
        c2y: at(5),
      );
    }
    return Key2D(at(0), at(1));
  }

  /// This key as [Key2D.fromJson] reads it.
  List<Object> toJson() => switch (curve) {
    Key2DCurve.linear => [time, value],
    Key2DCurve.stepped => [time, value, 'stepped'],
    Key2DCurve.bezier => [time, value, c1x, c1y, c2x, c2y],
  };
}

/// What a clip keys of a bone: each a timeline of [Key2D]s, values in the
/// bone's own terms, relative to its setup pose (rotation added to it,
/// x and y added, scales and shears multiplied and added).
const List<String> boneChannels2D = [
  'rotate',
  'x',
  'y',
  'scaleX',
  'scaleY',
  'shearX',
  'shearY',
];

/// One clip: bones' timelines, slots' attachments and tints, IK mixes and
/// events, over [duration] seconds.
final class Clip2D {
  /// A clip called [name].
  const Clip2D({
    required this.name,
    this.duration = 1,
    this.loop = true,
    this.bones = const {},
    this.attachments = const {},
    this.colors = const {},
    this.ik = const {},
    this.events = const [],
    this.drawOrder = const [],
  });

  /// What an animator state names.
  final String name;

  /// How long, seconds.
  final double duration;

  /// Whether it loops by default.
  final bool loop;

  /// Bone → channel ([boneChannels2D]) → keys.
  final Map<String, Map<String, List<Key2D>>> bones;

  /// Slot → the attachment shown from each time on: (time, name; empty
  /// for none).
  final Map<String, List<(double, String)>> attachments;

  /// Slot → its tint from each time on: (time, ARGB), eased linearly.
  final Map<String, List<(double, int)>> colors;

  /// IK constraint → its mix's keys.
  final Map<String, List<Key2D>> ik;

  /// Names sent as the clip passes a time: (time, name).
  final List<(double, String)> events;

  /// The slots' draw order from each time on: (time, slot names, first
  /// drawn first; slots not named follow, in the skeleton's order). A hand
  /// passing behind the body and back.
  final List<(double, List<String>)> drawOrder;

  /// This clip with the given fields changed.
  Clip2D copyWith({
    String? name,
    double? duration,
    bool? loop,
    Map<String, Map<String, List<Key2D>>>? bones,
    Map<String, List<(double, String)>>? attachments,
    Map<String, List<(double, int)>>? colors,
    Map<String, List<Key2D>>? ik,
    List<(double, String)>? events,
    List<(double, List<String>)>? drawOrder,
  }) => Clip2D(
    name: name ?? this.name,
    duration: duration ?? this.duration,
    loop: loop ?? this.loop,
    bones: bones ?? this.bones,
    attachments: attachments ?? this.attachments,
    colors: colors ?? this.colors,
    ik: ik ?? this.ik,
    events: events ?? this.events,
    drawOrder: drawOrder ?? this.drawOrder,
  );

  /// Reads [toJson]'s shape.
  factory Clip2D.fromJson(String name, Map<String, dynamic> json) {
    List<Key2D> keys(Object? list) => [
      for (final k in (list as List?) ?? const []) Key2D.fromJson(k),
    ];
    List<(double, T)> stamps<T>(Object? list, T Function(Object?) read) => [
      for (final e in (list as List?) ?? const [])
        if (e is List && e.length >= 2) ((e[0] as num).toDouble(), read(e[1])),
    ];
    Map<String, V> each<V>(Object? map, V Function(Object?) read) => {
      for (final e in ((map as Map?) ?? const {}).entries)
        '${e.key}': read(e.value),
    };
    return Clip2D(
      name: name,
      duration: (json['duration'] as num?)?.toDouble() ?? 1,
      loop: json['loop'] as bool? ?? true,
      bones: each(
        json['bones'],
        (b) => {
          for (final c in ((b as Map?) ?? const {}).entries)
            if (boneChannels2D.contains(c.key)) '${c.key}': keys(c.value),
        },
      ),
      attachments: each(
        json['attachments'],
        (l) => stamps(l, (v) => v is String ? v : ''),
      ),
      colors: each(json['colors'], (l) => stamps(l, (v) => (v as num).toInt())),
      ik: each(json['ik'], keys),
      events: stamps(json['events'], (v) => '$v'),
      drawOrder: stamps(
        json['drawOrder'],
        (v) => [for (final s in (v as List?) ?? const []) '$s'],
      ),
    );
  }

  /// This clip as JSON (its name is its key in the skeleton's clips).
  Map<String, dynamic> toJson() {
    List<List<Object>> stamps<T extends Object>(List<(double, T)> list) => [
      for (final (t, v) in list) [t, v],
    ];
    return {
      'duration': duration,
      if (!loop) 'loop': false,
      if (bones.isNotEmpty)
        'bones': {
          for (final b in bones.entries)
            b.key: {
              for (final c in b.value.entries)
                c.key: [for (final k in c.value) k.toJson()],
            },
        },
      if (attachments.isNotEmpty)
        'attachments': {
          for (final s in attachments.entries) s.key: stamps(s.value),
        },
      if (colors.isNotEmpty)
        'colors': {for (final s in colors.entries) s.key: stamps(s.value)},
      if (ik.isNotEmpty)
        'ik': {
          for (final e in ik.entries)
            e.key: [for (final k in e.value) k.toJson()],
        },
      if (events.isNotEmpty) 'events': stamps(events),
      if (drawOrder.isNotEmpty)
        'drawOrder': [
          for (final (t, order) in drawOrder) [t, order],
        ],
    };
  }
}

/// A 2-D skeleton, saved as `.skeleton2d.json`: what a skeleton component
/// draws and an animator plays.
///
/// - [bones], parents first; [slots] in draw order; [skins], the first the
///   default; [atlas], where their images are.
/// - [groups]: named sets of bones (`upper`, `leftArm`) a bone mask names.
/// - [ik] constraints; [mirror] pairs (where the names don't say).
/// - [clips], by name.
final class Skeleton2DFile {
  /// A skeleton.
  const Skeleton2DFile({
    this.atlas = '',
    this.bones = const [],
    this.slots = const [],
    this.skins = const [],
    this.groups = const {},
    this.ik = const [],
    this.mirror = const {},
    this.clips = const {},
  });

  /// The file ending of a 2-D skeleton.
  static const String extension = 'skeleton2d.json';

  /// The newest file format version this reads.
  static const int formatVersion = 1;

  /// The atlas (a `.jsprite` or a packed atlas) its images come from.
  final String atlas;

  /// Its bones, parents first.
  final List<Bone2D> bones;

  /// Its slots, first drawn first.
  final List<Slot2D> slots;

  /// Its skins, the default first.
  final List<Skin2D> skins;

  /// Named sets of bones, for masks.
  final Map<String, List<String>> groups;

  /// Its IK constraints, in the order they solve.
  final List<Ik2DConstraint> ik;

  /// Twin bones across the body, where their names don't say so.
  final Map<String, String> mirror;

  /// Its clips, by name.
  final Map<String, Clip2D> clips;

  /// Whether [path] names a 2-D skeleton.
  static bool isSkeleton(String path) =>
      path.toLowerCase().endsWith('.$extension');

  /// The twin of the bone (or slot) called [name] across the body: from
  /// [mirror] (either way round), else by its name (`arm.L` and `arm.R`,
  /// `leftEar` and `rightEar`) when the skeleton has a bone or slot so
  /// called; null for none.
  String? twinOf(String name) {
    final paired = mirror[name];
    if (paired != null) return paired;
    for (final e in mirror.entries) {
      if (e.value == name) return e.key;
    }
    final other = MirrorNames.otherSide(name);
    if (other == null) return null;
    final known =
        bones.any((b) => b.name == other) || slots.any((s) => s.name == other);
    return known ? other : null;
  }

  /// [clip] mirrored: each bone's keys on its twin ([twinOf]) and the
  /// twin's on it — the other arm swinging, the other leg leading — and
  /// slots' keys likewise; bones without a twin keep theirs.
  Clip2D mirroredClip(Clip2D clip) {
    String twin(String name) => twinOf(name) ?? name;
    return clip.copyWith(
      bones: {for (final b in clip.bones.entries) twin(b.key): b.value},
      attachments: {
        for (final s in clip.attachments.entries) twin(s.key): s.value,
      },
      colors: {for (final s in clip.colors.entries) twin(s.key): s.value},
      drawOrder: [
        for (final (t, order) in clip.drawOrder)
          (t, [for (final s in order) twin(s)]),
      ],
    );
  }

  /// The bone called [name], or null.
  Bone2D? boneNamed(String name) {
    for (final b in bones) {
      if (b.name == name) return b;
    }
    return null;
  }

  /// What is wrong with it, in words; empty when nothing is.
  List<String> validate() {
    final problems = <String>[];
    final seen = <String>{};
    for (final b in bones) {
      if (b.name.isEmpty) problems.add('A bone has no name.');
      if (!seen.add(b.name)) problems.add('Two bones are called "${b.name}".');
      if (b.parent.isNotEmpty && !seen.contains(b.parent)) {
        problems.add('Bone "${b.name}" comes before its parent "${b.parent}".');
      }
    }
    final slotNames = <String>{};
    for (final s in slots) {
      if (!slotNames.add(s.name)) {
        problems.add('Two slots are called "${s.name}".');
      }
      if (!seen.contains(s.bone)) {
        problems.add('Slot "${s.name}" is on "${s.bone}", which is no bone.');
      }
    }
    for (final skin in skins) {
      for (final slot in skin.attachments.entries) {
        if (!slotNames.contains(slot.key)) {
          problems.add(
            'Skin "${skin.name}" dresses slot "${slot.key}", which is none.',
          );
        }
        for (final a in slot.value.entries) {
          problems.addAll(
            a.value.problems('Part "${a.key}" of slot "${slot.key}"', seen),
          );
        }
      }
    }
    for (final c in ik) {
      if (c.bones.isEmpty || c.bones.length > 2) {
        problems.add('IK "${c.name}" turns one bone or two.');
      }
      for (final b in [...c.bones, c.target]) {
        if (!seen.contains(b)) {
          problems.add('IK "${c.name}" names "$b", which is no bone.');
        }
      }
    }
    for (final g in groups.entries) {
      for (final b in g.value) {
        if (!seen.contains(b)) {
          problems.add('Group "${g.key}" names "$b", which is no bone.');
        }
      }
    }
    for (final clip in clips.values) {
      for (final b in clip.bones.keys) {
        if (!seen.contains(b)) {
          problems.add('Clip "${clip.name}" keys "$b", which is no bone.');
        }
      }
      for (final s in {
        ...clip.attachments.keys,
        ...clip.colors.keys,
        for (final (_, order) in clip.drawOrder) ...order,
      }) {
        if (!slotNames.contains(s)) {
          problems.add('Clip "${clip.name}" keys slot "$s", which is none.');
        }
      }
    }
    return problems;
  }

  /// The version [json] declares; 1 when it declares none.
  static int versionOf(Map json) =>
      readFormatVersion(json, 'version', kind: '2-D skeleton', missing: 1);

  /// Reads [toJson]'s shape; a newer version than [formatVersion] throws an
  /// [UnsupportedFormatVersionException].
  factory Skeleton2DFile.fromJson(Map<String, dynamic> json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        '2-D skeleton',
        version,
        formatVersion,
      );
    }
    List<T> list<T>(String key, T Function(Map<String, dynamic>) read) => [
      for (final e in (json[key] as List?) ?? const [])
        if (e is Map) read(e.cast<String, dynamic>()),
    ];
    return readingJson(
      '2-D skeleton',
      () => Skeleton2DFile(
        atlas: json['atlas'] as String? ?? '',
        bones: list('bones', Bone2D.fromJson),
        slots: list('slots', Slot2D.fromJson),
        skins: list('skins', Skin2D.fromJson),
        groups: {
          for (final g in ((json['groups'] as Map?) ?? const {}).entries)
            '${g.key}': [
              for (final b in (g.value as List?) ?? const [])
                if (b is String) b,
            ],
        },
        ik: list('ik', Ik2DConstraint.fromJson),
        mirror: {
          for (final e in ((json['mirror'] as Map?) ?? const {}).entries)
            if (e.value is String) '${e.key}': e.value as String,
        },
        clips: {
          for (final c in ((json['clips'] as Map?) ?? const {}).entries)
            if (c.value is Map)
              '${c.key}': Clip2D.fromJson(
                '${c.key}',
                (c.value as Map).cast<String, dynamic>(),
              ),
        },
      ),
    );
  }

  /// Reads [source], the text of a `.skeleton2d.json`.
  factory Skeleton2DFile.parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic>) {
      throw FormatException('A 2-D skeleton is a JSON object.', source);
    }
    return Skeleton2DFile.fromJson(json);
  }

  /// The `.skeleton2d.json` form.
  Map<String, dynamic> toJson() => {
    'version': formatVersion,
    if (atlas.isNotEmpty) 'atlas': atlas,
    'bones': [for (final b in bones) b.toJson()],
    'slots': [for (final s in slots) s.toJson()],
    if (skins.isNotEmpty) 'skins': [for (final s in skins) s.toJson()],
    if (groups.isNotEmpty) 'groups': groups,
    if (ik.isNotEmpty) 'ik': [for (final c in ik) c.toJson()],
    if (mirror.isNotEmpty) 'mirror': mirror,
    if (clips.isNotEmpty)
      'clips': {for (final c in clips.values) c.name: c.toJson()},
  };

  /// [toJson] as text indented by two spaces.
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// A copy with the given fields replaced.
  Skeleton2DFile copyWith({
    String? atlas,
    List<Bone2D>? bones,
    List<Slot2D>? slots,
    List<Skin2D>? skins,
    Map<String, List<String>>? groups,
    List<Ik2DConstraint>? ik,
    Map<String, String>? mirror,
    Map<String, Clip2D>? clips,
  }) => Skeleton2DFile(
    atlas: atlas ?? this.atlas,
    bones: bones ?? this.bones,
    slots: slots ?? this.slots,
    skins: skins ?? this.skins,
    groups: groups ?? this.groups,
    ik: ik ?? this.ik,
    mirror: mirror ?? this.mirror,
    clips: clips ?? this.clips,
  );
}
