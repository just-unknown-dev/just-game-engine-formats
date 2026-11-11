/// A model's rig: which of its bones are which humanoid bones, which is its
/// root, and which way it faces. Saved beside the model as
/// `<model>.rig.json`.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import 'humanoid_bone.dart';
import 'rig_expression.dart';
import 'rig_springs.dart';

/// One of a model's six axis directions, as a rig says which way the model
/// faces and which way is up.
enum RigAxis {
  /// +X.
  positiveX('+x'),

  /// -X.
  negativeX('-x'),

  /// +Y.
  positiveY('+y'),

  /// -Y.
  negativeY('-y'),

  /// +Z.
  positiveZ('+z'),

  /// -Z.
  negativeZ('-z');

  const RigAxis(this.key);

  /// How a rig file writes it.
  final String key;

  /// The axis [key] names, or null.
  static RigAxis? fromKey(String? key) {
    for (final a in values) {
      if (a.key == key) return a;
    }
    return null;
  }

  /// The axis as a vector: one of x, y, z is ±1.
  (double, double, double) get vector => switch (this) {
    positiveX => (1, 0, 0),
    negativeX => (-1, 0, 0),
    positiveY => (0, 1, 0),
    negativeY => (0, -1, 0),
    positiveZ => (0, 0, 1),
    negativeZ => (0, 0, -1),
  };
}

/// A named run of bones in a rig — a tail, a tentacle, an arm — from
/// [start] down to [end]: what retargeting between rigs that are not both
/// humanoid matches by [name] (Unreal's retarget chains).
class RigChain {
  /// The chain [name] from [start] to [end] (bones by node name).
  const RigChain({
    required this.name,
    required this.start,
    required this.end,
    this.ik = false,
  });

  /// What the chain is called; a chain of the same name in another rig is
  /// its partner.
  final String name;

  /// Its first bone.
  final String start;

  /// Its last bone, at or below [start].
  final String end;

  /// Whether, once a clip's turns are copied onto this chain, its [end]
  /// is moved by IK to where the source's is (scaled as the body is): a
  /// leg whose foot stays planted where the source's does.
  final bool ik;

  /// Reads [toJson]'s shape.
  factory RigChain.fromJson(Map<String, dynamic> json) => RigChain(
    name: json['name'] as String? ?? '',
    start: json['start'] as String? ?? '',
    end: json['end'] as String? ?? '',
    ik: json['ik'] as bool? ?? false,
  );

  /// This chain as JSON.
  Map<String, dynamic> toJson() => {
    'name': name,
    'start': start,
    'end': end,
    if (ik) 'ik': true,
  };

  /// A copy with the given fields replaced.
  RigChain copyWith({String? name, String? start, String? end, bool? ik}) =>
      RigChain(
        name: name ?? this.name,
        start: start ?? this.start,
        end: end ?? this.end,
        ik: ik ?? this.ik,
      );

  @override
  bool operator ==(Object other) =>
      other is RigChain &&
      other.name == name &&
      other.start == start &&
      other.end == end &&
      other.ik == ik;

  @override
  int get hashCode => Object.hash(name, start, end, ik);
}

/// A model's rig: what retargeting, humanoid bone masks and IK read about
/// its skeleton.
///
/// - [humanoid]: which of the model's bones (by node name) is which
///   [HumanoidBone]. A clip from any humanoid plays on any other through
///   it.
/// - [root]: the bone the body moves by (the retarget root); empty for the
///   humanoid hips, or the skeleton's top joint on a rig without them.
/// - [forward] and [up]: which way the model faces and which way is up, in
///   its own axes (glTF's +Z forward, +Y up by default).
/// - [chains]: named runs of bones ([RigChain]) — a tail, a wing — that
///   clips move between rigs by, chain to chain of the same name, where
///   the two are not both humanoid.
/// - [mirror]: bones that are each other's twin across the body where
///   their names don't say so (`hand.L` and `hand.R` do; `wing_a` and
///   `wing_b` don't), for clips played mirrored.
/// - [springs] and [colliders]: runs of bones that swing on their own
///   ([RigSpring]: hair, a tail) and the balls and capsules they are kept
///   out of ([RigCollider]), for a spring bones component.
/// - [expressions]: named sets of face shapes ([RigExpression]: `happy`,
///   `blink`) a morph targets component shows by name.
/// - [base]: another rig file this one is laid over; what this one leaves
///   out comes from it.
///
/// Saved beside its model as `<model>.rig.json` ([sidecarOf]).
final class RigFile {
  /// A rig.
  const RigFile({
    this.humanoid = const {},
    this.root = '',
    this.forward = RigAxis.positiveZ,
    this.up = RigAxis.positiveY,
    this.base = '',
    this.chains = const [],
    this.mirror = const {},
    this.springs = const [],
    this.colliders = const [],
    this.expressions = const [],
  });

  /// The file ending of a rig.
  static const String extension = 'rig.json';

  /// The newest file format version this reads.
  static const int formatVersion = 1;

  /// Which of the model's bones is which humanoid bone.
  final Map<HumanoidBone, String> humanoid;

  /// The bone the body moves by; empty for the default.
  final String root;

  /// Which way the model faces, in its own axes.
  final RigAxis forward;

  /// Which way is up, in its own axes.
  final RigAxis up;

  /// The rig file this one is laid over; empty for none.
  final String base;

  /// Its named runs of bones, for retargeting by chain.
  final List<RigChain> chains;

  /// Twin bones across the body, by name, each pair written once (either
  /// way round): where a mirrored clip puts one's turns, it puts the
  /// other's.
  final Map<String, String> mirror;

  /// Its runs of bones that swing on their own.
  final List<RigSpring> springs;

  /// What its springs are kept out of.
  final List<RigCollider> colliders;

  /// Its named sets of face shapes.
  final List<RigExpression> expressions;

  /// The expression called [name], or null.
  RigExpression? expressionNamed(String name) {
    for (final e in expressions) {
      if (e.name == name) return e;
    }
    return null;
  }

  /// The spring called [name], or null.
  RigSpring? springNamed(String name) {
    for (final s in springs) {
      if (s.name == name) return s;
    }
    return null;
  }

  /// The twin [mirror] names for the bone [name], either way round; null
  /// when it names none.
  String? mirrorOf(String name) {
    final direct = mirror[name];
    if (direct != null) return direct;
    for (final e in mirror.entries) {
      if (e.value == name) return e.key;
    }
    return null;
  }

  /// The chain called [name], or null.
  RigChain? chainNamed(String name) {
    for (final c in chains) {
      if (c.name == name) return c;
    }
    return null;
  }

  /// Where the rig of the model at [modelPath] is saved.
  static String sidecarOf(String modelPath) => '$modelPath.$extension';

  /// Whether [path] names a rig.
  static bool isRig(String path) => path.toLowerCase().endsWith('.$extension');

  /// The model a rig saved at [rigPath] belongs to; null when [rigPath] is
  /// not a rig.
  static String? modelOf(String rigPath) => isRig(rigPath)
      ? rigPath.substring(0, rigPath.length - extension.length - 1)
      : null;

  /// Whether it maps any humanoid bone.
  bool get isHumanoid => humanoid.isNotEmpty;

  /// The model bone [bone] is mapped to, or null.
  String? boneOf(HumanoidBone bone) {
    final name = humanoid[bone];
    return name == null || name.isEmpty ? null : name;
  }

  /// The humanoid bone the model bone [name] is mapped to, or null.
  HumanoidBone? humanoidOf(String name) {
    for (final e in humanoid.entries) {
      if (e.value == name) return e.key;
    }
    return null;
  }

  /// The required humanoid bones it leaves unmapped.
  List<HumanoidBone> get missingRequired => [
    for (final b in HumanoidBone.required)
      if (boneOf(b) == null) b,
  ];

  /// This rig with [bone] mapped to [name]; unmapped when [name] is null or
  /// empty.
  RigFile withBone(HumanoidBone bone, String? name) {
    final next = {...humanoid};
    if (name == null || name.isEmpty) {
      next.remove(bone);
    } else {
      next[bone] = name;
    }
    return copyWith(humanoid: next);
  }

  /// This rig laid over [under]: what this one sets wins, the rest comes
  /// from [under]. [base] becomes [under]'s.
  RigFile over(RigFile under) => RigFile(
    humanoid: {...under.humanoid, ...humanoid},
    root: root.isEmpty ? under.root : root,
    forward: forward,
    up: up,
    base: under.base,
    chains: [
      ...chains,
      for (final c in under.chains)
        if (chainNamed(c.name) == null) c,
    ],
    mirror: {...under.mirror, ...mirror},
    springs: [
      ...springs,
      for (final s in under.springs)
        if (springNamed(s.name) == null) s,
    ],
    colliders: colliders.isEmpty ? under.colliders : colliders,
    expressions: [
      ...expressions,
      for (final e in under.expressions)
        if (expressionNamed(e.name) == null) e,
    ],
  );

  /// What is wrong with it, in words; empty when nothing is.
  List<String> validate() {
    final problems = <String>[];
    if (isHumanoid) {
      final missing = missingRequired;
      if (missing.isNotEmpty) {
        problems.add(
          'The humanoid map leaves out ${missing.map((b) => b.key).join(', ')}.',
        );
      }
      final seen = <String, HumanoidBone>{};
      for (final e in humanoid.entries) {
        if (e.value.isEmpty) continue;
        final other = seen[e.value];
        if (other != null) {
          problems.add(
            'Bone "${e.value}" is both ${other.key} and ${e.key.key}.',
          );
        } else {
          seen[e.value] = e.key;
        }
      }
    }
    final chainNames = <String>{};
    for (final c in chains) {
      if (c.name.trim().isEmpty) {
        problems.add('A chain has no name.');
      } else if (!chainNames.add(c.name)) {
        problems.add('Two chains are called "${c.name}".');
      }
      if (c.start.isEmpty || c.end.isEmpty) {
        problems.add('Chain "${c.name}" needs a first and a last bone.');
      }
    }
    final springNames = <String>{};
    for (final s in springs) {
      if (s.name.trim().isEmpty) {
        problems.add('A spring has no name.');
      } else if (!springNames.add(s.name)) {
        problems.add('Two springs are called "${s.name}".');
      }
      if (s.start.isEmpty) {
        problems.add('Spring "${s.name}" needs a first bone.');
      }
      if (s.drag < 0 || s.drag > 1) {
        problems.add('Spring "${s.name}": drag is 0 to 1.');
      }
    }
    for (final c in colliders) {
      if (c.bone.isEmpty) problems.add('A collider is on no bone.');
      if (c.radius < 0) {
        problems.add('A collider on "${c.bone}" has a radius below 0.');
      }
    }
    final expressionNames = <String>{};
    for (final e in expressions) {
      if (e.name.trim().isEmpty) {
        problems.add('An expression has no name.');
      } else if (!expressionNames.add(e.name)) {
        problems.add('Two expressions are called "${e.name}".');
      }
    }
    final twins = <String>{};
    for (final e in mirror.entries) {
      if (e.key.isEmpty || e.value.isEmpty) {
        problems.add('A mirror pair leaves a bone out.');
      }
      for (final bone in [e.key, e.value]) {
        if (bone.isNotEmpty && e.key != e.value && !twins.add(bone)) {
          problems.add('Bone "$bone" has two mirror twins.');
        }
      }
    }
    final (fx, fy, fz) = forward.vector;
    final (ux, uy, uz) = up.vector;
    if (fx * ux + fy * uy + fz * uz != 0) {
      problems.add(
        'Forward (${forward.key}) and up (${up.key}) are on the same axis.',
      );
    }
    return problems;
  }

  /// The version [json] declares; 1 when it declares none.
  static int versionOf(Map json) =>
      readFormatVersion(json, 'version', kind: 'rig', missing: 1);

  /// Reads [toJson]'s shape. A file declaring a newer version than
  /// [formatVersion] throws an [UnsupportedFormatVersionException]; a
  /// value of the wrong type, a [FormatException]. Humanoid keys it does not
  /// know are left out.
  factory RigFile.fromJson(Map<String, dynamic> json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException('rig', version, formatVersion);
    }
    return readingJson('Rig', () {
      final map = (json['humanoid'] as Map?) ?? const {};
      return RigFile(
        humanoid: {
          for (final e in map.entries)
            if (HumanoidBone.fromKey('${e.key}') case final bone?)
              if (e.value is String && (e.value as String).isNotEmpty)
                bone: e.value as String,
        },
        root: json['root'] as String? ?? '',
        forward:
            RigAxis.fromKey(json['forward'] as String?) ?? RigAxis.positiveZ,
        up: RigAxis.fromKey(json['up'] as String?) ?? RigAxis.positiveY,
        base: json['base'] as String? ?? '',
        chains: [
          for (final c in (json['chains'] as List?) ?? const [])
            if (c is Map) RigChain.fromJson(c.cast<String, dynamic>()),
        ],
        mirror: {
          for (final e in ((json['mirror'] as Map?) ?? const {}).entries)
            if (e.value is String) '${e.key}': e.value as String,
        },
        springs: [
          for (final s in (json['springs'] as List?) ?? const [])
            if (s is Map) RigSpring.fromJson(s.cast<String, dynamic>()),
        ],
        colliders: [
          for (final c in (json['colliders'] as List?) ?? const [])
            if (c is Map) RigCollider.fromJson(c.cast<String, dynamic>()),
        ],
        expressions: [
          for (final e in (json['expressions'] as List?) ?? const [])
            if (e is Map) RigExpression.fromJson(e.cast<String, dynamic>()),
        ],
      );
    });
  }

  /// Reads [source], the text of a `.rig.json`, as [fromJson] does; a
  /// [FormatException] when it is not a JSON object.
  factory RigFile.parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic>) {
      throw FormatException('A rig is a JSON object.', source);
    }
    return RigFile.fromJson(json);
  }

  /// The `.rig.json` form: `version`, and the rest when not the default.
  /// Humanoid bones are written in [HumanoidBone]'s order.
  Map<String, dynamic> toJson() => {
    'version': formatVersion,
    if (base.isNotEmpty) 'base': base,
    if (chains.isNotEmpty) 'chains': [for (final c in chains) c.toJson()],
    if (mirror.isNotEmpty) 'mirror': mirror,
    if (springs.isNotEmpty) 'springs': [for (final s in springs) s.toJson()],
    if (colliders.isNotEmpty)
      'colliders': [for (final c in colliders) c.toJson()],
    if (expressions.isNotEmpty)
      'expressions': [for (final e in expressions) e.toJson()],
    if (root.isNotEmpty) 'root': root,
    if (forward != RigAxis.positiveZ) 'forward': forward.key,
    if (up != RigAxis.positiveY) 'up': up.key,
    if (humanoid.isNotEmpty)
      'humanoid': {for (final b in HumanoidBone.values) b.key: ?boneOf(b)},
  };

  /// [toJson] as text indented by two spaces.
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// A copy with the given fields replaced.
  RigFile copyWith({
    Map<HumanoidBone, String>? humanoid,
    String? root,
    RigAxis? forward,
    RigAxis? up,
    String? base,
    List<RigChain>? chains,
    Map<String, String>? mirror,
    List<RigSpring>? springs,
    List<RigCollider>? colliders,
    List<RigExpression>? expressions,
  }) => RigFile(
    humanoid: humanoid ?? this.humanoid,
    root: root ?? this.root,
    forward: forward ?? this.forward,
    up: up ?? this.up,
    base: base ?? this.base,
    chains: chains ?? this.chains,
    mirror: mirror ?? this.mirror,
    springs: springs ?? this.springs,
    colliders: colliders ?? this.colliders,
    expressions: expressions ?? this.expressions,
  );

  @override
  bool operator ==(Object other) =>
      other is RigFile &&
      other.root == root &&
      other.forward == forward &&
      other.up == up &&
      other.base == base &&
      _sameList(other.chains, chains) &&
      _sameList(other.springs, springs) &&
      _sameList(other.colliders, colliders) &&
      _sameList(other.expressions, expressions) &&
      _sameMap(other.mirror, mirror) &&
      _sameMap(other.humanoid, humanoid);

  @override
  int get hashCode => Object.hash(
    root,
    forward,
    up,
    base,
    Object.hashAllUnordered([
      for (final e in humanoid.entries) Object.hash(e.key, e.value),
    ]),
  );

  static bool _sameList<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _sameMap<K>(Map<K, String> a, Map<K, String> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }
}
