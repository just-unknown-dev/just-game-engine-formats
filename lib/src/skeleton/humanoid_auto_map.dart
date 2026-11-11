/// Finding a model's humanoid bones from its node names and tree: the
/// names Mixamo, Unreal, VRoid, Unity, Rigify and Blender give them, then
/// the tree's shape where names say nothing.
library;

import 'humanoid_bone.dart';
import 'rig_file.dart';

/// What [HumanoidAutoMap.map] found: the humanoid map, and what it could
/// not find.
final class HumanoidAutoMapResult {
  /// A result.
  const HumanoidAutoMapResult(this.humanoid, this.notes);

  /// Which node (by name) is each humanoid bone.
  final Map<HumanoidBone, String> humanoid;

  /// What it noticed, in words: required bones not found, guesses made by
  /// the tree's shape.
  final List<String> notes;

  /// The required bones it did not find.
  List<HumanoidBone> get missingRequired => [
    for (final b in HumanoidBone.required)
      if (!humanoid.containsKey(b)) b,
  ];

  /// Whether every required bone was found.
  bool get isComplete => missingRequired.isEmpty;

  /// [humanoid] as a rig.
  RigFile toRig({RigFile base = const RigFile()}) =>
      base.copyWith(humanoid: humanoid);
}

/// Finds a skeleton's humanoid bones.
///
/// Names first: each node's name is lowered, stripped of rig prefixes
/// (`mixamorig:`, `DEF-`, `J_Bip_C_`, a namespace), its side read
/// (`.L`, `_r`, `Left…`, `L_`), and the rest looked up among the names
/// tools give each bone. The tree then fills in what names leave unclear:
/// the hips are where the legs and spine part; the spine's bones are
/// shared out from the hips to where the arms branch; a limb's bones are
/// counted down its chain.
abstract final class HumanoidAutoMap {
  /// The humanoid map of a skeleton whose nodes are called [names] (null
  /// for a node without one) with [parents] (-1 for a root). Only the nodes
  /// in [candidates] are considered — a model's joints — or every named
  /// node when null.
  static HumanoidAutoMapResult map(
    List<String?> names,
    List<int> parents, {
    Set<int>? candidates,
  }) => _Mapper(names, parents, candidates).run();

  /// [name] as the auto-map reads it: its side and what is left, lowered
  /// with rig prefixes and separators taken out.
  static (HumanoidSide, String) normalise(String name) => _normalise(name);
}

/// A bone kind before its side is known.
enum _Kind {
  hips,
  spine,
  chest,
  upperChest,
  neck,
  head,
  eye,
  jaw,
  shoulder,
  upperArm,
  lowerArm,
  hand,
  upperLeg,
  lowerLeg,
  foot,
  toes,
  thumb,
  indexFinger,
  middle,
  ring,
  little,
}

/// Names tools give each kind, normalised (lower case, no separators).
const Map<_Kind, List<String>> _names = {
  _Kind.hips: ['hips', 'hip', 'pelvis', 'cog', 'centerofgravity'],
  _Kind.spine: [
    'spine',
    'spine0',
    'spine00',
    'spine01',
    'abdomen',
    'waist',
    'lowerback',
    'spinelower',
    'torso',
  ],
  _Kind.chest: [
    'chest',
    'spine1',
    'spine02',
    'spinemiddle',
    'spinemid',
    'thorax',
  ],
  _Kind.upperChest: [
    'upperchest',
    'spine2',
    'spine03',
    'spineupper',
    'chestupper',
    'upperbody',
  ],
  _Kind.neck: ['neck', 'neck0', 'neck01', 'neck1', 'necklower'],
  _Kind.head: ['head'],
  _Kind.eye: ['eye', 'eyeball'],
  _Kind.jaw: ['jaw', 'chin'],
  _Kind.shoulder: ['shoulder', 'clavicle', 'collar', 'collarbone', 'scapula'],
  _Kind.upperArm: [
    'upperarm',
    'uparm',
    'arm',
    'humerus',
    'armupper',
    'arm01',
    'upperarm01',
  ],
  _Kind.lowerArm: [
    'lowerarm',
    'forearm',
    'loarm',
    'lowarm',
    'armlower',
    'elbow',
    'radius',
    'arm02',
    'forearm01',
    'lowerarm01',
  ],
  _Kind.hand: ['hand', 'wrist'],
  _Kind.upperLeg: [
    'upperleg',
    'upleg',
    'thigh',
    'femur',
    'legupper',
    'thigh01',
    'upperleg01',
  ],
  _Kind.lowerLeg: [
    'lowerleg',
    'leg',
    'calf',
    'shin',
    'knee',
    'loleg',
    'leglower',
    'calf01',
    'shin01',
    'lowerleg01',
  ],
  _Kind.foot: ['foot', 'ankle'],
  _Kind.toes: ['toes', 'toe', 'toebase', 'ball', 'toe01', 'toes01'],
  _Kind.thumb: ['thumb'],
  _Kind.indexFinger: ['index', 'indexfinger', 'pointer', 'fore', 'forefinger'],
  _Kind.middle: ['middle', 'middlefinger', 'mid'],
  _Kind.ring: ['ring', 'ringfinger'],
  _Kind.little: ['little', 'pinky', 'pinkie', 'littlefinger', 'small'],
};

/// Prefixes rigs put before a bone's own name, normalised.
const List<String> _prefixes = [
  'mixamorig',
  'def',
  'org',
  'mch',
  'bip001',
  'bip01',
  'bip',
  'ccbase',
  'rig',
  'armature',
  'skeleton',
];

/// Rigify's spine, named by number: whole names, normalised.
const Map<String, _Kind> _rigify = {
  'defspine': _Kind.hips,
  'defspine001': _Kind.spine,
  'defspine002': _Kind.chest,
  'defspine003': _Kind.upperChest,
  'defspine004': _Kind.neck,
  'defspine006': _Kind.head,
};

final RegExp _separators = RegExp(r'[\s_.\-|]+');

(HumanoidSide, String) _normalise(String raw) {
  var name = raw;
  var side = HumanoidSide.center;
  // VRoid: J_Bip_L_UpperArm — the side a word of its own after the rig's.
  final vroid = RegExp(
    r'^J_(?:Bip|Adj|Sec)_([LRC])_',
    caseSensitive: false,
  ).firstMatch(name);
  if (vroid != null) {
    final s = vroid.group(1)!.toLowerCase();
    side = s == 'l'
        ? HumanoidSide.left
        : s == 'r'
        ? HumanoidSide.right
        : HumanoidSide.center;
    return (side, _strip(name.substring(vroid.end)));
  }
  // A namespace or a path: what follows its last ':' or '|'.
  final cut = name.lastIndexOf(RegExp(r'[:|]'));
  if (cut >= 0) name = name.substring(cut + 1);
  // Side markers at the end: .L, _l, -R, " L", Left, _left.
  final end = RegExp(
    r'(?:[\s_.\-](l|r|left|right)|(left|right))$',
    caseSensitive: false,
  ).firstMatch(name);
  if (end != null) {
    final s = (end.group(1) ?? end.group(2))!.toLowerCase();
    side = s.startsWith('l') ? HumanoidSide.left : HumanoidSide.right;
    name = name.substring(0, end.start);
  } else {
    // At the start: Left…, L_…, l.…, LeftHandIndex1.
    final start = RegExp(
      r'^(?:(left|right)|(l|r)[\s_.\-])',
      caseSensitive: false,
    ).firstMatch(name);
    if (start != null) {
      final s = (start.group(1) ?? start.group(2))!.toLowerCase();
      side = s.startsWith('l') ? HumanoidSide.left : HumanoidSide.right;
      name = name.substring(start.end);
    } else {
      // In the middle, between separators: DEF-thigh.L.001, hand_l_02.
      final mid = RegExp(
        r'[\s_.\-](l|r|left|right)[\s_.\-]',
        caseSensitive: false,
      ).firstMatch(name);
      if (mid != null) {
        final s = mid.group(1)!.toLowerCase();
        side = s.startsWith('l') ? HumanoidSide.left : HumanoidSide.right;
        name = name.substring(0, mid.start) + name.substring(mid.end - 1);
      }
    }
  }
  return (side, _strip(name));
}

/// [name] lowered, without separators or rig prefixes.
String _strip(String name) {
  var flat = name.toLowerCase().replaceAll(_separators, '');
  // Prefixes, while one still leaves a name.
  var stripped = true;
  while (stripped) {
    stripped = false;
    for (final p in _prefixes) {
      if (flat.startsWith(p) && flat.length > p.length) {
        flat = flat.substring(p.length);
        stripped = true;
        break;
      }
    }
  }
  return flat;
}

/// A node's reading: its side, kind, and for a finger its segment (0–2).
final class _Read {
  _Read(this.side, this.kind, [this.segment = -1, this.number = -1]);

  final HumanoidSide side;
  final _Kind kind;
  final int segment;

  /// The trailing number on a name like `spine_03`; -1 for none.
  final int number;
}

_Read? _readName(String raw) {
  final (side, flat) = _normalise(raw);
  if (flat.isEmpty) return null;
  // Rigify's numbered spine.
  final whole = raw.toLowerCase().replaceAll(_separators, '');
  if (_rigify[whole] case final kind?) return _Read(HumanoidSide.center, kind);
  // Fingers: thumb1, index_02, middleproximal, ringdistal, pinky3, f_index.
  for (final kind in const [
    _Kind.thumb,
    _Kind.indexFinger,
    _Kind.middle,
    _Kind.ring,
    _Kind.little,
  ]) {
    for (final n in _names[kind]!) {
      final hand = flat.indexOf('hand$n');
      final at = flat.startsWith(n)
          ? 0
          : flat.startsWith('f$n')
          ? 1
          : hand >= 0
          ? hand + 4
          : -1;
      if (at < 0) continue;
      final rest = flat.substring(at + n.length).replaceFirst('finger', '');
      final segment = switch (rest) {
        '' || '1' || '01' || 'proximal' || 'prox' => 0,
        '2' || '02' || 'intermediate' || 'middle' || 'mid' => 1,
        '3' || '03' || 'distal' || 'dist' => 2,
        'metacarpal' || 'meta' || 'carpal' => kind == _Kind.thumb ? 0 : -1,
        _ => RegExp(r'^\d+$').hasMatch(rest) ? -1 : -2,
      };
      // A metacarpal of a finger, or a tip's end bone (index4): no bone of
      // the set. Anything else: not this finger after all.
      if (segment == -1) return null;
      if (segment == -2) continue;
      return _Read(side, kind, segment);
    }
  }
  // Whole names first, then a name and a number (spine_03).
  for (final e in _names.entries) {
    if (e.value.contains(flat)) return _Read(side, e.key);
  }
  final numbered = RegExp(r'^([a-z]+?)0*(\d+)$').firstMatch(flat);
  if (numbered != null) {
    final stem = numbered.group(1)!;
    final number = int.parse(numbered.group(2)!);
    for (final e in _names.entries) {
      if (e.value.contains(stem)) return _Read(side, e.key, -1, number);
    }
  }
  return null;
}

final class _Mapper {
  _Mapper(this.names, this.parents, Set<int>? candidates)
    : count = names.length,
      candidates =
          candidates ??
          {
            for (var i = 0; i < names.length; i++)
              if (names[i] != null) i,
          } {
    for (var i = 0; i < count; i++) {
      final p = parents[i];
      if (p >= 0 && p < count) children[p].add(i);
    }
  }

  final List<String?> names;
  final List<int> parents;
  final int count;
  final Set<int> candidates;
  late final List<List<int>> children = [
    for (var i = 0; i < count; i++) <int>[],
  ];
  final Map<HumanoidBone, int> found = {};
  final List<String> notes = [];

  late final List<_Read?> reads = [
    for (var i = 0; i < count; i++)
      candidates.contains(i) && names[i] != null ? _readName(names[i]!) : null,
  ];

  bool isAbove(int a, int node) {
    for (var p = parents[node]; p >= 0; p = parents[p]) {
      if (p == a) return true;
    }
    return false;
  }

  int depthOf(int node) {
    var d = 0;
    for (var p = parents[node]; p >= 0; p = parents[p]) {
      d++;
    }
    return d;
  }

  /// Candidate nodes below [node] (itself included when [self]).
  Iterable<int> below(int node, {bool self = false}) sync* {
    if (self) yield node;
    for (final c in children[node]) {
      yield* below(c, self: candidates.contains(c));
    }
  }

  /// The first node, shallowest, read as [kind] on [side] (and under
  /// [under] when given).
  int firstOf(_Kind kind, HumanoidSide side, {int? under}) {
    var best = -1, bestDepth = 1 << 30;
    for (var i = 0; i < count; i++) {
      final r = reads[i];
      if (r == null || r.kind != kind || r.side != side) continue;
      if (under != null && !isAbove(under, i)) continue;
      if (found.containsValue(i)) continue;
      final d = depthOf(i);
      if (d < bestDepth) {
        best = i;
        bestDepth = d;
      }
    }
    return best;
  }

  void put(HumanoidBone bone, int node) {
    if (node < 0 || found.containsKey(bone) || found.containsValue(node)) {
      return;
    }
    found[bone] = node;
  }

  HumanoidAutoMapResult run() {
    _hips();
    final hips = found[HumanoidBone.hips];
    if (hips != null) {
      _legs(HumanoidSide.left, hips);
      _legs(HumanoidSide.right, hips);
      _spine(hips);
      final top =
          found[HumanoidBone.upperChest] ??
          found[HumanoidBone.chest] ??
          found[HumanoidBone.spine];
      _arms(HumanoidSide.left, top ?? hips);
      _arms(HumanoidSide.right, top ?? hips);
      _head(top ?? hips);
      _fingers(HumanoidSide.left);
      _fingers(HumanoidSide.right);
    }
    for (final b in HumanoidBone.required) {
      if (!found.containsKey(b)) notes.add('No ${b.key} found.');
    }
    return HumanoidAutoMapResult({
      for (final b in HumanoidBone.values)
        if (found[b] case final node?) b: names[node]!,
    }, notes);
  }

  void _hips() {
    var hips = firstOf(_Kind.hips, HumanoidSide.center);
    if (hips < 0) {
      // A node whose subtree holds both legs and a spine: the deepest
      // candidate with a left and a right child chain going down.
      for (var i = 0; i < count; i++) {
        if (!candidates.contains(i)) continue;
        var left = false, right = false;
        for (final n in below(i)) {
          final r = reads[n];
          if (r == null) continue;
          if (r.kind == _Kind.upperLeg || r.kind == _Kind.lowerLeg) {
            if (r.side == HumanoidSide.left) left = true;
            if (r.side == HumanoidSide.right) right = true;
          }
        }
        if (left && right && children[i].length >= 2) {
          if (hips < 0 || isAbove(hips, i)) hips = i;
        }
      }
      if (hips >= 0) notes.add('The hips were found by the tree\'s shape.');
    }
    if (hips >= 0) put(HumanoidBone.hips, hips);
  }

  void _legs(HumanoidSide side, int hips) {
    final left = side == HumanoidSide.left;
    final upper = firstOf(_Kind.upperLeg, side, under: hips);
    // Mixamo's "Leg" is the lower leg, its "UpLeg" the upper.
    put(left ? HumanoidBone.leftUpperLeg : HumanoidBone.rightUpperLeg, upper);
    if (upper < 0) return;
    final lower = firstOf(_Kind.lowerLeg, side, under: upper);
    put(left ? HumanoidBone.leftLowerLeg : HumanoidBone.rightLowerLeg, lower);
    final foot = firstOf(_Kind.foot, side, under: lower < 0 ? upper : lower);
    put(left ? HumanoidBone.leftFoot : HumanoidBone.rightFoot, foot);
    if (foot >= 0) {
      put(
        left ? HumanoidBone.leftToes : HumanoidBone.rightToes,
        firstOf(_Kind.toes, side, under: foot),
      );
    }
    // By the chain where names left gaps: thigh → shin → foot → toes.
    if (lower < 0 || foot < 0) {
      final chain = _chainBelow(upper);
      if (lower < 0 && chain.isNotEmpty) {
        put(
          left ? HumanoidBone.leftLowerLeg : HumanoidBone.rightLowerLeg,
          chain[0],
        );
      }
      if (foot < 0 && chain.length > 1) {
        put(left ? HumanoidBone.leftFoot : HumanoidBone.rightFoot, chain[1]);
      }
      notes.add(
        'The ${left ? 'left' : 'right'} leg was followed down its '
        'chain.',
      );
    }
  }

  /// Candidate nodes straight down from [node]: each the first candidate
  /// child, while there is one.
  List<int> _chainBelow(int node) {
    final out = <int>[];
    var at = node;
    while (true) {
      final next = children[at].where(candidates.contains).toList();
      if (next.isEmpty) return out;
      at = next.first;
      out.add(at);
    }
  }

  void _spine(int hips) {
    // The nodes from the hips down to where the arms (or the neck) branch.
    final shoulders = <int>[
      for (final side in const [HumanoidSide.left, HumanoidSide.right])
        ...[
          firstOf(_Kind.shoulder, side, under: hips),
          firstOf(_Kind.upperArm, side, under: hips),
        ].where((n) => n >= 0),
    ];
    final neck = firstOf(_Kind.neck, HumanoidSide.center, under: hips);
    final head = firstOf(_Kind.head, HumanoidSide.center, under: hips);
    final anchor = shoulders.isNotEmpty
        ? shoulders.first
        : (neck >= 0 ? neck : head);
    if (anchor < 0) return;
    // The spine: from the hips' child toward [anchor], up to its parent
    // (or the neck's parent when the arms branch above the neck).
    final path = <int>[];
    for (var p = parents[anchor]; p >= 0 && p != hips; p = parents[p]) {
      if (candidates.contains(p) && p != neck) path.add(p);
    }
    final spine = path.reversed.toList();
    if (spine.isEmpty) return;
    // Named ones where names say; the rest shared out along the chain.
    final named = <_Kind, int>{};
    for (final n in spine) {
      final r = reads[n];
      if (r == null) continue;
      if (r.kind == _Kind.spine && r.number > 0) {
        // spine_01..spine_05: numbers, not names.
        continue;
      }
      if (const [_Kind.spine, _Kind.chest, _Kind.upperChest].contains(r.kind)) {
        named.putIfAbsent(r.kind, () => n);
      }
    }
    if (named.length == spine.length) {
      put(HumanoidBone.spine, named[_Kind.spine] ?? -1);
      put(HumanoidBone.chest, named[_Kind.chest] ?? -1);
      put(HumanoidBone.upperChest, named[_Kind.upperChest] ?? -1);
      return;
    }
    switch (spine.length) {
      case 1:
        put(HumanoidBone.spine, spine[0]);
      case 2:
        put(HumanoidBone.spine, spine[0]);
        put(HumanoidBone.chest, spine[1]);
      default:
        put(HumanoidBone.spine, spine.first);
        put(
          HumanoidBone.chest,
          spine[(spine.length - 1) ~/ 2 == 0 ? 1 : (spine.length - 1) ~/ 2],
        );
        put(HumanoidBone.upperChest, spine.last);
    }
  }

  void _head(int top) {
    final neck = firstOf(_Kind.neck, HumanoidSide.center, under: top);
    put(HumanoidBone.neck, neck);
    final head = firstOf(
      _Kind.head,
      HumanoidSide.center,
      under: neck < 0 ? top : neck,
    );
    put(HumanoidBone.head, head);
    if (head < 0) return;
    put(HumanoidBone.jaw, firstOf(_Kind.jaw, HumanoidSide.center, under: head));
    put(
      HumanoidBone.leftEye,
      firstOf(_Kind.eye, HumanoidSide.left, under: head),
    );
    put(
      HumanoidBone.rightEye,
      firstOf(_Kind.eye, HumanoidSide.right, under: head),
    );
  }

  void _arms(HumanoidSide side, int top) {
    final left = side == HumanoidSide.left;
    final hips = found[HumanoidBone.hips]!;
    final shoulder = firstOf(_Kind.shoulder, side, under: hips);
    var upper = firstOf(
      _Kind.upperArm,
      side,
      under: shoulder < 0 ? hips : shoulder,
    );
    if (shoulder >= 0 && upper < 0) {
      // A shoulder with an unnamed chain below: its first child.
      final chain = _chainBelow(shoulder);
      if (chain.isNotEmpty) upper = chain.first;
    }
    put(
      left ? HumanoidBone.leftShoulder : HumanoidBone.rightShoulder,
      shoulder,
    );
    put(left ? HumanoidBone.leftUpperArm : HumanoidBone.rightUpperArm, upper);
    if (upper < 0) return;
    var lower = firstOf(_Kind.lowerArm, side, under: upper);
    var hand = firstOf(_Kind.hand, side, under: lower < 0 ? upper : lower);
    if (lower < 0 || hand < 0) {
      final chain = _chainBelow(upper);
      if (lower < 0 && chain.isNotEmpty) lower = chain[0];
      if (hand < 0 && chain.length > 1) hand = chain[1];
      notes.add(
        'The ${left ? 'left' : 'right'} arm was followed down its '
        'chain.',
      );
    }
    put(left ? HumanoidBone.leftLowerArm : HumanoidBone.rightLowerArm, lower);
    put(left ? HumanoidBone.leftHand : HumanoidBone.rightHand, hand);
  }

  void _fingers(HumanoidSide side) {
    final left = side == HumanoidSide.left;
    final hand = found[left ? HumanoidBone.leftHand : HumanoidBone.rightHand];
    if (hand == null) return;
    const kinds = {
      _Kind.thumb: ['ThumbMetacarpal', 'ThumbProximal', 'ThumbDistal'],
      _Kind.indexFinger: ['IndexProximal', 'IndexIntermediate', 'IndexDistal'],
      _Kind.middle: ['MiddleProximal', 'MiddleIntermediate', 'MiddleDistal'],
      _Kind.ring: ['RingProximal', 'RingIntermediate', 'RingDistal'],
      _Kind.little: ['LittleProximal', 'LittleIntermediate', 'LittleDistal'],
    };
    for (final MapEntry(key: kind, value: keys) in kinds.entries) {
      // Named segments where each node has its own; else down the chain.
      final bySegment = <int, int>{};
      final all = <int>[];
      for (final n in below(hand)) {
        final r = reads[n];
        if (r == null || r.kind != kind) continue;
        if (r.side != side && r.side != HumanoidSide.center) continue;
        all.add(n);
        bySegment.putIfAbsent(r.segment, () => n);
      }
      if (all.isEmpty) continue;
      all.sort((a, b) => depthOf(a).compareTo(depthOf(b)));
      final named = bySegment.length == all.length;
      for (var s = 0; s < 3; s++) {
        final node = named
            ? bySegment[s] ?? -1
            : (s < all.length ? all[s] : -1);
        put(
          HumanoidBone.fromKey('${left ? 'left' : 'right'}${keys[s]}')!,
          node,
        );
      }
    }
  }
}
