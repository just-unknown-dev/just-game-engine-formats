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
class AnimatorMask {
  /// A mask of [bones] (by node name), each with everything under it when
  /// [recursive].
  const AnimatorMask({this.bones = const [], this.recursive = true});

  /// The bones it lets through, by node name.
  final List<String> bones;

  /// Whether a bone brings every bone under it.
  final bool recursive;

  /// Whether it lets every bone through.
  bool get isEmpty => bones.isEmpty;

  /// Reads [toJson]'s shape.
  factory AnimatorMask.fromJson(Map<String, dynamic> json) => AnimatorMask(
    bones: [
      for (final b in (json['bones'] as List?) ?? const [])
        if (b is String) b,
    ],
    recursive: json['recursive'] as bool? ?? true,
  );

  /// This mask as JSON: `bones`, and `recursive` when off.
  Map<String, dynamic> toJson() => {
    'bones': bones,
    if (!recursive) 'recursive': false,
  };

  /// A copy with the given fields replaced.
  AnimatorMask copyWith({List<String>? bones, bool? recursive}) => AnimatorMask(
    bones: bones ?? this.bones,
    recursive: recursive ?? this.recursive,
  );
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
    if (!mask.isEmpty || !mask.recursive) 'mask': mask.toJson(),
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
