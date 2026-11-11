/// An animator graph's states.
library;

import '../skeleton/clip_ref.dart';
import 'animator_behaviour.dart';
import 'animator_blend_tree.dart';
import 'animator_driver.dart';
import 'animator_events.dart';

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
    this.empty = false,
    this.speedParam = '',
    this.cycleOffset = 0,
    this.cycleOffsetParam = '',
    this.tags = const [],
    this.events = const [],
    this.windows = const [],
    this.drivers = const [],
    this.behaviours = const [],
    this.mirror = false,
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

  /// Plays nothing: on an upper layer, the layers below show through while
  /// it is in this state. Unity's empty state. A format 3 feature.
  final bool empty;

  /// A number parameter [speed] is multiplied by, read every frame; empty
  /// for none. A format 3 feature.
  final String speedParam;

  /// Where in its clip the state starts, 0–1. A format 3 feature.
  final double cycleOffset;

  /// A number parameter, 0–1, read on entry, that stands in for
  /// [cycleOffset] — to start a run on the foot the walk was on. Empty for
  /// none. A format 3 feature.
  final String cycleOffsetParam;

  /// Words game code asks about — `attack`, `locomotion` — whatever the
  /// state is called. A format 3 feature.
  final List<String> tags;

  /// Names sent as the clip passes a moment of it. A format 3 feature.
  final List<AnimatorEvent> events;

  /// Stretches of the clip that are open while it is inside them. A format
  /// 3 feature.
  final List<AnimatorWindow> windows;

  /// Parameters the state writes as it is entered or left. A format 3
  /// feature.
  final List<AnimatorDriver> drivers;

  /// Game code it runs as it is entered, played and left, in order. A
  /// format 3 feature.
  final List<AnimatorStateBehaviour> behaviours;

  /// Whether its clip — or its blend tree's — plays with left and right
  /// swapped (a 3-D model's, through its rig): a left punch from a right
  /// one. A format 3 feature.
  final bool mirror;

  /// The clip this state plays.
  String get clipName => clip.isEmpty ? name : clip;

  /// [clipName] as it plays: mirrored ([ClipRef.mirrorKey]) when [mirror].
  String get playedClip => mirror ? ClipRef.mirrorKey(clipName) : clipName;

  /// The format version it needs: 3 with any format 3 field, else what its
  /// blend tree needs, else 1.
  int get neededVersion {
    if (empty ||
        mirror ||
        speedParam.isNotEmpty ||
        cycleOffset != 0 ||
        cycleOffsetParam.isNotEmpty ||
        tags.isNotEmpty ||
        events.isNotEmpty ||
        windows.isNotEmpty ||
        drivers.isNotEmpty ||
        behaviours.isNotEmpty) {
      return 3;
    }
    return blend?.neededVersion ?? 1;
  }

  /// The parameters it reads or writes: its blend tree's, its speed and
  /// cycle offset parameters, and its drivers' (written and copied from).
  Set<String> get parameters => {
    ...?blend?.parameters,
    if (speedParam.isNotEmpty) speedParam,
    if (cycleOffsetParam.isNotEmpty) cycleOffsetParam,
    for (final d in drivers) ...[
      d.parameter,
      if (d.op == AnimatorDriverOp.copy) d.source,
    ],
  };

  /// Every clip it can play: its own, or its blend tree's. None when
  /// [empty].
  Set<String> get clips => empty
      ? const {}
      : blend != null
      ? blend!.clips
      : {clipName};

  /// Every clip it can play as it plays it: [clips], mirrored where it or
  /// its blend tree's motions say.
  Set<String> get playedClips => empty
      ? const {}
      : blend != null
      ? blend!.playedClips(mirror: mirror)
      : {playedClip};

  /// A copy with [rename] applied to every parameter it reads or writes.
  AnimatorState renameParameters(String Function(String) rename) {
    String r(String p) => p.isEmpty ? p : rename(p);
    return copyWith(
      blend: blend?.renameParameters(rename),
      speedParam: r(speedParam),
      cycleOffsetParam: r(cycleOffsetParam),
      drivers: [
        for (final d in drivers)
          d.copyWith(parameter: r(d.parameter), source: r(d.source)),
      ],
    );
  }

  /// A copy playing the clips [map] gives for its own: a state that
  /// played the clip of its name gets the mapped one written into [clip].
  AnimatorState mapClips(String Function(String clip) map) {
    if (empty) return this;
    if (blend != null) return copyWith(blend: blend!.mapClips(map));
    final mapped = map(clipName);
    return mapped == clipName ? this : copyWith(clip: mapped);
  }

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
    empty: json['empty'] as bool? ?? false,
    speedParam: json['speedParam'] as String? ?? '',
    cycleOffset: (json['cycleOffset'] as num?)?.toDouble() ?? 0,
    cycleOffsetParam: json['cycleOffsetParam'] as String? ?? '',
    tags: [
      for (final t in (json['tags'] as List?) ?? const [])
        if (t is String) t,
    ],
    events: [
      for (final e in (json['events'] as List?) ?? const [])
        if (e is Map) AnimatorEvent.fromJson(e.cast<String, dynamic>()),
    ],
    windows: [
      for (final w in (json['windows'] as List?) ?? const [])
        if (w is Map) AnimatorWindow.fromJson(w.cast<String, dynamic>()),
    ],
    drivers: [
      for (final d in (json['drivers'] as List?) ?? const [])
        if (d is Map) AnimatorDriver.fromJson(d.cast<String, dynamic>()),
    ],
    behaviours: [
      for (final b in (json['behaviours'] as List?) ?? const [])
        if (b is Map)
          AnimatorStateBehaviour.fromJson(b.cast<String, dynamic>()),
    ],
    mirror: json['mirror'] as bool? ?? false,
  );

  /// This state as a JSON map: `name`, `x` and `y` always; every other
  /// field only when not the default.
  Map<String, dynamic> toJson() => {
    'name': name,
    if (empty) 'empty': true,
    if (clip.isNotEmpty) 'clip': clip,
    if (mirror) 'mirror': true,
    if (speed != 1.0) 'speed': speed,
    if (speedParam.isNotEmpty) 'speedParam': speedParam,
    if (cycleOffset != 0) 'cycleOffset': cycleOffset,
    if (cycleOffsetParam.isNotEmpty) 'cycleOffsetParam': cycleOffsetParam,
    if (loop != null) 'loop': loop,
    if (timeline.isNotEmpty) 'timeline': timeline,
    if (tags.isNotEmpty) 'tags': tags,
    'x': x,
    'y': y,
    if (blend != null) 'blend': blend!.toJson(),
    if (events.isNotEmpty) 'events': [for (final e in events) e.toJson()],
    if (windows.isNotEmpty) 'windows': [for (final w in windows) w.toJson()],
    if (drivers.isNotEmpty) 'drivers': [for (final d in drivers) d.toJson()],
    if (behaviours.isNotEmpty)
      'behaviours': [for (final b in behaviours) b.toJson()],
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
    bool? empty,
    String? speedParam,
    double? cycleOffset,
    String? cycleOffsetParam,
    List<String>? tags,
    List<AnimatorEvent>? events,
    List<AnimatorWindow>? windows,
    List<AnimatorDriver>? drivers,
    List<AnimatorStateBehaviour>? behaviours,
    bool? mirror,
  }) => AnimatorState(
    name: name ?? this.name,
    clip: clip ?? this.clip,
    speed: speed ?? this.speed,
    loop: clearLoop ? null : loop ?? this.loop,
    timeline: timeline ?? this.timeline,
    x: x ?? this.x,
    y: y ?? this.y,
    blend: clearBlend ? null : blend ?? this.blend,
    empty: empty ?? this.empty,
    speedParam: speedParam ?? this.speedParam,
    cycleOffset: cycleOffset ?? this.cycleOffset,
    cycleOffsetParam: cycleOffsetParam ?? this.cycleOffsetParam,
    tags: tags ?? this.tags,
    events: events ?? this.events,
    windows: windows ?? this.windows,
    drivers: drivers ?? this.drivers,
    behaviours: behaviours ?? this.behaviours,
    mirror: mirror ?? this.mirror,
  );
}
