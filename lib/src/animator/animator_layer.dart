/// An animator graph's layers: machines run side by side, each over the
/// ones below it. A format 3 feature.
library;

import 'animator_machine.dart';

/// How a layer goes over the layers below it.
enum AnimatorLayerBlending {
  /// Its pose replaces theirs, by its weight (where its mask lets it).
  override,

  /// Its pose, less its clips' first frames, is added to theirs: a lean or
  /// a breath over any locomotion. 3-D only; a sprite treats it as
  /// [override].
  additive;

  /// The blending [raw] names; [override] for anything else.
  static AnimatorLayerBlending parse(Object? raw) =>
      values.asNameMap()[raw] ?? override;
}

/// Which bones of a 3-D model a layer moves: the upper body for a strike
/// over a run. Empty moves all of them. Means nothing to a sprite.
///
/// Either a bone mask file ([asset], a `.bonemask.json` — weights per bone,
/// body parts that fit every humanoid) or a list of [bones] here. With
/// [meshSpace] the layer blends its rotations in the model's space: an upper
/// body keeps the way its clip faces it however the hips under it turn.
class AnimatorMask {
  /// A mask of [bones] (by node name), each with everything under it when
  /// [recursive] — or the mask file at [asset].
  const AnimatorMask({
    this.bones = const [],
    this.recursive = true,
    this.asset = '',
    this.meshSpace = false,
  });

  /// The bones it lets through, by node name; read when [asset] is empty.
  final List<String> bones;

  /// Whether a bone brings every bone under it.
  final bool recursive;

  /// A bone mask file (`.bonemask.json`) to use instead of [bones]; empty
  /// for none.
  final String asset;

  /// Whether the layer blends rotations in the model's space (as a mask
  /// file's `space: mesh` says too).
  final bool meshSpace;

  /// Whether it lets every bone through.
  bool get isEmpty => bones.isEmpty && asset.isEmpty;

  /// Reads [toJson]'s shape.
  factory AnimatorMask.fromJson(Map<String, dynamic> json) => AnimatorMask(
    bones: [
      for (final b in (json['bones'] as List?) ?? const [])
        if (b is String) b,
    ],
    recursive: json['recursive'] as bool? ?? true,
    asset: json['asset'] as String? ?? '',
    meshSpace: json['meshSpace'] as bool? ?? false,
  );

  /// This mask as JSON: `asset` or `bones`, and `recursive` and
  /// `meshSpace` when not the default.
  Map<String, dynamic> toJson() => {
    if (asset.isNotEmpty) 'asset': asset,
    if (asset.isEmpty || bones.isNotEmpty) 'bones': bones,
    if (!recursive) 'recursive': false,
    if (meshSpace) 'meshSpace': true,
  };

  /// A copy with the given fields replaced.
  AnimatorMask copyWith({
    List<String>? bones,
    bool? recursive,
    String? asset,
    bool? meshSpace,
  }) => AnimatorMask(
    bones: bones ?? this.bones,
    recursive: recursive ?? this.recursive,
    asset: asset ?? this.asset,
    meshSpace: meshSpace ?? this.meshSpace,
  );

  @override
  bool operator ==(Object other) =>
      other is AnimatorMask &&
      other.recursive == recursive &&
      other.asset == asset &&
      other.meshSpace == meshSpace &&
      _sameList(other.bones, bones);

  @override
  int get hashCode =>
      Object.hash(recursive, asset, meshSpace, Object.hashAll(bones));

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// A machine that runs beside the base layer's and goes over the layers
/// below it: an upper-body strike over the legs' run, a hurt flash over
/// whatever the body is doing. Its states start in its own entry; the
/// parameters are the graph's, shared by every layer.
///
/// A [slot] layer runs no states: it plays what game code starts on it —
/// an action (`.animaction.json`), Unreal's montage — and shows the layers
/// below while nothing plays.
class AnimatorLayer {
  /// A layer called [name] over the ones below, by [weight] (or
  /// [weightParam]), [blending] where [mask] lets it, running [machine] —
  /// or, a [slot], playing actions.
  const AnimatorLayer({
    required this.name,
    this.weight = 1,
    this.weightParam = '',
    this.blending = AnimatorLayerBlending.override,
    this.mask = const AnimatorMask(),
    this.machine = const AnimatorMachine(),
    this.slot = false,
  });

  /// What the editor and game code call it.
  final String name;

  /// How much of it shows, 0–1, unless [weightParam] is set.
  final double weight;

  /// A number parameter, 0–1, read every frame for its weight; empty for
  /// [weight].
  final String weightParam;

  /// How it goes over the layers below.
  final AnimatorLayerBlending blending;

  /// The bones it moves; empty for all.
  final AnimatorMask mask;

  /// Its state machine; not run when it is a [slot].
  final AnimatorMachine machine;

  /// Whether it plays actions game code starts on it, by its [name],
  /// rather than running [machine].
  final bool slot;

  /// Reads [toJson]'s shape: the layer's own keys, and its machine's
  /// contents in the same map.
  factory AnimatorLayer.fromJson(Map<String, dynamic> json) => AnimatorLayer(
    name: json['name'] as String? ?? '',
    weight: (json['weight'] as num?)?.toDouble() ?? 1,
    weightParam: json['weightParam'] as String? ?? '',
    blending: AnimatorLayerBlending.parse(json['blending']),
    mask: json['mask'] is Map
        ? AnimatorMask.fromJson((json['mask'] as Map).cast<String, dynamic>())
        : const AnimatorMask(),
    machine: AnimatorMachine.fromJson({...json, 'name': '', 'x': 0, 'y': 0}),
    slot: json['slot'] as bool? ?? false,
  );

  /// This layer as JSON: `name`, `weight`, the rest when set, and its
  /// machine's contents.
  Map<String, dynamic> toJson() => {
    'name': name,
    'weight': weight,
    if (weightParam.isNotEmpty) 'weightParam': weightParam,
    if (blending != AnimatorLayerBlending.override) 'blending': blending.name,
    if (!mask.isEmpty || !mask.recursive || mask.meshSpace)
      'mask': mask.toJson(),
    if (slot) 'slot': true,
    ...machine.contentsToJson(),
  };

  /// A copy with the given fields replaced.
  AnimatorLayer copyWith({
    String? name,
    double? weight,
    String? weightParam,
    AnimatorLayerBlending? blending,
    AnimatorMask? mask,
    AnimatorMachine? machine,
    bool? slot,
  }) => AnimatorLayer(
    name: name ?? this.name,
    weight: weight ?? this.weight,
    weightParam: weightParam ?? this.weightParam,
    blending: blending ?? this.blending,
    mask: mask ?? this.mask,
    machine: machine ?? this.machine,
    slot: slot ?? this.slot,
  );
}
