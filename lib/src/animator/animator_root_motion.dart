/// Root motion: a 3-D character moved by its clips' own travel.
library;

/// How much of the root bone's travel moves the character.
enum AnimatorRootMotionMode {
  /// Along the ground only: the clip's rise and fall (a jump's arc, a
  /// walk's bob) stays in the pose, and gravity keeps its say.
  horizontal,

  /// Every way: up and down too — a climb, a vault.
  full;

  /// The mode [value] names; [horizontal] for anything else.
  static AnimatorRootMotionMode parse(Object? value) =>
      value == 'full' ? full : horizontal;
}

/// A graph whose 3-D clips move the character: how far the [bone] travels
/// each frame moves the entity (or its character body), and is taken out
/// of the pose drawn, so the feet stay where they land. Only where an
/// animator says to (`applyRootMotion`). A format 3 feature.
class AnimatorRootMotion {
  /// Root motion from [bone] (the skeleton's root when empty), [mode].
  const AnimatorRootMotion({
    this.bone = '',
    this.mode = AnimatorRootMotionMode.horizontal,
  });

  /// The bone whose travel moves the character — the hips, say; empty for
  /// the skeleton's root.
  final String bone;

  /// How much of its travel.
  final AnimatorRootMotionMode mode;

  /// Reads [toJson]'s shape.
  factory AnimatorRootMotion.fromJson(Map<String, dynamic> json) =>
      AnimatorRootMotion(
        bone: json['bone'] as String? ?? '',
        mode: AnimatorRootMotionMode.parse(json['mode']),
      );

  /// `bone` and `mode`, each when set.
  Map<String, dynamic> toJson() => {
    if (bone.isNotEmpty) 'bone': bone,
    if (mode != AnimatorRootMotionMode.horizontal) 'mode': mode.name,
  };

  /// A copy with the given fields replaced.
  AnimatorRootMotion copyWith({String? bone, AnimatorRootMotionMode? mode}) =>
      AnimatorRootMotion(bone: bone ?? this.bone, mode: mode ?? this.mode);
}
