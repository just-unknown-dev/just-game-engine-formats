/// An animator graph's states.
library;

import 'animator_blend_tree.dart';

/// A state: one clip, playing.
class AnimatorState {
  /// A state called [name] playing the clip of the same name at normal
  /// speed, looping as the clip does, with no timeline, drawn at the
  /// editor's origin.
  const AnimatorState({
    required this.name,
    this.clip = '',
    this.speed = 1.0,
    this.loop,
    this.timeline = '',
    this.x = 0,
    this.y = 0,
    this.blend,
  });

  /// What transitions and the graph's entry call it. Names should be
  /// unique: the first state of a name is the one a graph uses.
  final String name;

  /// The clip to play; empty plays the clip named like the state.
  final String clip;

  /// How fast the clip plays, given to the sprite animation on entry; 1
  /// is as authored.
  final double speed;

  /// Overrides whether the clip loops; null takes the clip's own.
  final bool? loop;

  /// A `.timeline.json` the entity's Timeline Player plays from its start
  /// on entering this state; a transition's exit time then reads the
  /// timeline's progress, not the clip's. Empty for none.
  final String timeline;

  /// Where the node sits in a graph editor. Means nothing at runtime.
  final double x;

  /// The other half of [x]: where the node sits in a graph editor. Means
  /// nothing at runtime.
  final double y;

  /// Plays several clips weighted by parameters instead of [clip]; null
  /// for one clip. A format 2 feature.
  final AnimatorBlendTree? blend;

  /// The clip this state plays.
  String get clipName => clip.isEmpty ? name : clip;

  /// Reads [toJson]'s shape; a missing key takes the constructor's
  /// default.
  factory AnimatorState.fromJson(Map<String, dynamic> json) => AnimatorState(
    name: json['name'] as String? ?? '',
    clip: json['clip'] as String? ?? '',
    speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
    loop: json['loop'] as bool?,
    timeline: json['timeline'] as String? ?? '',
    x: (json['x'] as num?)?.toDouble() ?? 0,
    y: (json['y'] as num?)?.toDouble() ?? 0,
    blend: json['blend'] is Map
        ? AnimatorBlendTree.fromJson(
            (json['blend'] as Map).cast<String, dynamic>(),
          )
        : null,
  );

  /// This state as a JSON map: `name`, `x` and `y` always; `clip`,
  /// `speed`, `loop`, `timeline` and `blend` only when not the default.
  Map<String, dynamic> toJson() => {
    'name': name,
    if (clip.isNotEmpty) 'clip': clip,
    if (speed != 1.0) 'speed': speed,
    if (loop != null) 'loop': loop,
    if (timeline.isNotEmpty) 'timeline': timeline,
    'x': x,
    'y': y,
    if (blend != null) 'blend': blend!.toJson(),
  };

  /// A copy with the given fields replaced. A null argument keeps the old
  /// value, so [clearLoop] is how [loop] goes back to the clip's own.
  AnimatorState copyWith({
    String? name,
    String? clip,
    double? speed,
    bool? loop,
    bool clearLoop = false,
    String? timeline,
    double? x,
    double? y,
    AnimatorBlendTree? blend,
    bool clearBlend = false,
  }) => AnimatorState(
    name: name ?? this.name,
    clip: clip ?? this.clip,
    speed: speed ?? this.speed,
    loop: clearLoop ? null : loop ?? this.loop,
    timeline: timeline ?? this.timeline,
    x: x ?? this.x,
    y: y ?? this.y,
    blend: clearBlend ? null : blend ?? this.blend,
  );
}
