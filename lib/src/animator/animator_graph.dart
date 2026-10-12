/// The animation state machine's data: what an `.animator.json` holds.
///
/// A graph is states (each playing one clip), transitions between them that
/// fire when their conditions hold, and the parameters those conditions
/// read. It knows nothing of entities; the engine's `AnimatorSystem` runs
/// it.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

// A whole number, or null for none — and for infinity, which JSON reads
// `1e400` as and no int can hold.
int? _toInt(num? v) => v != null && v.isFinite ? v.toInt() : null;

/// What kind of value a parameter holds.
enum AnimatorParameterType {
  /// A number, compared as a double.
  float,

  /// A whole number; a fractional default is truncated.
  int,

  /// True or false, staying as it was set.
  bool,

  /// A bool that a transition using it switches back off: "jumped", "hit".
  trigger,
}

/// A named value transitions are conditioned on.
class AnimatorParameter {
  /// A parameter called [name] — a float unless [type] says otherwise —
  /// starting at [defaultValue] (zero / false when null), and left to the
  /// game unless [binding] names a source.
  const AnimatorParameter({
    required this.name,
    this.type = AnimatorParameterType.float,
    this.defaultValue,
    this.binding,
  });

  /// What conditions and game code call it. The first parameter of a name
  /// is the one a graph uses.
  final String name;

  /// What kind of value it holds, which decides how a condition on it
  /// compares.
  final AnimatorParameterType type;

  /// A `num` or `bool` matching [type]; null is zero / false.
  final Object? defaultValue;

  /// The id of an `AnimatorBindings` source that writes this parameter every
  /// frame — `speedX`, `grounded` — so no game code has to. Null leaves it
  /// to the game.
  final String? binding;

  /// The value a fresh animator starts this parameter at. A default of the
  /// wrong kind — `true` on a number, say — is read as [asNumber] and
  /// [asBool] read it.
  Object get initialValue => switch (type) {
    AnimatorParameterType.float => asNumber(defaultValue),
    AnimatorParameterType.int => _toInt(asNumber(defaultValue)) ?? 0,
    AnimatorParameterType.bool => asBool(defaultValue),
    AnimatorParameterType.trigger => defaultValue == true,
  };

  /// [value] as a number, whatever it holds: a number as itself, a bool as
  /// 1 or 0, anything else as 0. A parameter bound to a source of the other
  /// kind — a float bound to `grounded` — reads this way rather than
  /// failing.
  static double asNumber(Object? value) => switch (value) {
    num() => value.toDouble(),
    true => 1.0,
    _ => 0.0,
  };

  /// [value] as a bool, whatever it holds: true, or a number other than 0.
  static bool asBool(Object? value) =>
      value == true || (value is num && value != 0);

  /// Reads [toJson]'s shape. A missing `name` is empty, a missing or
  /// unknown `type` is [AnimatorParameterType.float], and a blank
  /// `binding` is none.
  factory AnimatorParameter.fromJson(Map<String, dynamic> json) =>
      AnimatorParameter(
        name: json['name'] as String? ?? '',
        type:
            AnimatorParameterType.values.asNameMap()[json['type']] ??
            AnimatorParameterType.float,
        defaultValue: json['default'],
        binding: (json['binding'] as String?)?.trim().isEmpty ?? true
            ? null
            : (json['binding'] as String).trim(),
      );

  /// This parameter as a JSON map: `name` and `type` (the value's name),
  /// with `default` and `binding` only when set.
  Map<String, dynamic> toJson() => {
    'name': name,
    'type': type.name,
    if (defaultValue != null) 'default': defaultValue,
    if (binding != null) 'binding': binding,
  };

  /// A copy with the given fields replaced. A null argument keeps the old
  /// value, so [clearDefaultValue] is how the default is taken away (back
  /// to zero / false) and [clearBinding] how the binding is.
  AnimatorParameter copyWith({
    String? name,
    AnimatorParameterType? type,
    Object? defaultValue,
    bool clearDefaultValue = false,
    String? binding,
    bool clearBinding = false,
  }) => AnimatorParameter(
    name: name ?? this.name,
    type: type ?? this.type,
    defaultValue: clearDefaultValue ? null : defaultValue ?? this.defaultValue,
    binding: clearBinding ? null : binding ?? this.binding,
  );
}

/// How a condition compares its parameter with its value.
enum AnimatorOp {
  /// The parameter is above the value.
  greater('>'),

  /// The parameter is at or above the value.
  greaterOrEqual('>='),

  /// The parameter is below the value.
  less('<'),

  /// The parameter is at or below the value.
  lessOrEqual('<='),

  /// The parameter equals the value — exactly, for a float. A bool
  /// parameter tests this for every op but [notEquals].
  equals('=='),

  /// The parameter differs from the value.
  notEquals('!=');

  const AnimatorOp(this.symbol);

  /// The op as written, `>` to `!=`: what a condition's `op` key holds.
  final String symbol;

  /// The op [raw] names, by [symbol] (`>=`) or by name (`greaterOrEqual`);
  /// [equals] for anything else, null included.
  static AnimatorOp parse(Object? raw) {
    for (final op in values) {
      if (op.symbol == raw || op.name == raw) return op;
    }
    return AnimatorOp.equals;
  }
}

/// One test a transition makes: `speed > 10`, `grounded == true`. For a
/// trigger the op and value are ignored — it holds while the trigger is set.
class AnimatorCondition {
  /// A test of [parameter] by [op] against [value]; `== true` by default,
  /// which is what a bool or a trigger wants.
  const AnimatorCondition({
    required this.parameter,
    this.op = AnimatorOp.equals,
    this.value = true,
  });

  /// The name of the parameter tested. A condition on a parameter the
  /// graph lacks never holds.
  final String parameter;

  /// How the parameter is compared with [value]: as doubles for a number
  /// parameter (a bool reading as 1 or 0), as truth for a bool one.
  /// Ignored for a trigger.
  final AnimatorOp op;

  /// A `num` or a `bool`.
  final Object value;

  /// Whether this holds for [current], the parameter's value now.
  bool holds(Object? current, AnimatorParameterType type) {
    if (type == AnimatorParameterType.trigger) return current == true;
    if (type == AnimatorParameterType.bool) {
      final wanted = AnimatorParameter.asBool(value);
      final now = AnimatorParameter.asBool(current);
      return op == AnimatorOp.notEquals ? now != wanted : now == wanted;
    }
    // A number parameter may hold a bool — bound to a bool source — and a
    // condition's value may be one: both read as 1 or 0, never a failure.
    final a = AnimatorParameter.asNumber(current);
    final b = AnimatorParameter.asNumber(value);
    return switch (op) {
      AnimatorOp.greater => a > b,
      AnimatorOp.greaterOrEqual => a >= b,
      AnimatorOp.less => a < b,
      AnimatorOp.lessOrEqual => a <= b,
      AnimatorOp.equals => a == b,
      AnimatorOp.notEquals => a != b,
    };
  }

  /// Reads [toJson]'s shape. A missing `param` is empty, an unknown `op` is
  /// [AnimatorOp.equals] and a missing `value` is true.
  factory AnimatorCondition.fromJson(Map<String, dynamic> json) =>
      AnimatorCondition(
        parameter: json['param'] as String? ?? '',
        op: AnimatorOp.parse(json['op']),
        value: json['value'] as Object? ?? true,
      );

  /// This condition as a JSON map: `param`, `op` (its symbol) and `value`.
  Map<String, dynamic> toJson() => {
    'param': parameter,
    'op': op.symbol,
    'value': value,
  };
}

/// How a blend tree places its motions.
enum AnimatorBlendType {
  /// Along one parameter: each motion at a threshold.
  oneD,

  /// Over two parameters: each motion at a point.
  twoD,
}

/// One clip of a blend tree, and where it sits.
class AnimatorBlendMotion {
  /// [clip] at [threshold] (1-D) or at ([x], [y]) (2-D), played at [speed].
  const AnimatorBlendMotion({
    required this.clip,
    this.threshold = 0,
    this.x = 0,
    this.y = 0,
    this.speed = 1.0,
  });

  /// The clip.
  final String clip;

  /// Where it sits on a 1-D tree's parameter.
  final double threshold;

  /// Where it sits on a 2-D tree's first parameter.
  final double x;

  /// Where it sits on a 2-D tree's second parameter.
  final double y;

  /// How fast it plays; 1 is as authored.
  final double speed;

  /// Reads [toJson]'s shape.
  factory AnimatorBlendMotion.fromJson(Map<String, dynamic> json) =>
      AnimatorBlendMotion(
        clip: json['clip'] as String? ?? '',
        threshold: (json['threshold'] as num?)?.toDouble() ?? 0,
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
      );

  /// This motion as JSON: `clip` always; the rest when not zero (or 1 for
  /// `speed`).
  Map<String, dynamic> toJson() => {
    'clip': clip,
    if (threshold != 0) 'threshold': threshold,
    if (x != 0) 'x': x,
    if (y != 0) 'y': y,
    if (speed != 1.0) 'speed': speed,
  };
}

/// A state that plays several clips at once, weighted by parameters: walk
/// to run by speed (1-D), or strafing in eight directions (2-D). A target
/// that can't blend (a sprite) plays the heaviest motion.
class AnimatorBlendTree {
  /// A tree of [motions] placed along [parameter] (and [parameterY] for
  /// [AnimatorBlendType.twoD]).
  const AnimatorBlendTree({
    this.type = AnimatorBlendType.oneD,
    required this.parameter,
    this.parameterY = '',
    this.motions = const [],
  });

  /// One or two parameters.
  final AnimatorBlendType type;

  /// The parameter motions are placed along (the x of a 2-D tree).
  final String parameter;

  /// A 2-D tree's second parameter.
  final String parameterY;

  /// The clips.
  final List<AnimatorBlendMotion> motions;

  /// Each motion's weight for parameter values [x] (and [y]); they sum to
  /// 1. 1-D: the two motions around [x] share it linearly (the end ones
  /// past either end). 2-D: by inverse squared distance, a motion exactly
  /// at the point taking it all.
  List<double> weights(double x, [double y = 0]) {
    final n = motions.length;
    final out = List<double>.filled(n, 0);
    if (n == 0) return out;
    if (n == 1) return out..[0] = 1;
    if (type == AnimatorBlendType.oneD) {
      final order = List<int>.generate(n, (i) => i)
        ..sort((a, b) => motions[a].threshold.compareTo(motions[b].threshold));
      if (x <= motions[order.first].threshold) return out..[order.first] = 1;
      if (x >= motions[order.last].threshold) return out..[order.last] = 1;
      for (var k = 0; k < n - 1; k++) {
        final a = motions[order[k]].threshold,
            b = motions[order[k + 1]].threshold;
        if (x >= a && x <= b) {
          final t = b > a ? (x - a) / (b - a) : 0.0;
          out[order[k]] = 1 - t;
          out[order[k + 1]] += t;
          return out;
        }
      }
      return out..[order.last] = 1;
    }
    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      final dx = x - motions[i].x, dy = y - motions[i].y;
      final d2 = dx * dx + dy * dy;
      if (d2 < 1e-12) {
        out.fillRange(0, n, 0);
        return out..[i] = 1;
      }
      out[i] = 1 / d2;
      sum += out[i];
    }
    for (var i = 0; i < n; i++) {
      out[i] /= sum;
    }
    return out;
  }

  /// Reads [toJson]'s shape.
  factory AnimatorBlendTree.fromJson(Map<String, dynamic> json) =>
      AnimatorBlendTree(
        type: json['type'] == '2d'
            ? AnimatorBlendType.twoD
            : AnimatorBlendType.oneD,
        parameter: json['parameter'] as String? ?? '',
        parameterY: json['parameterY'] as String? ?? '',
        motions: [
          for (final m in (json['motions'] as List?) ?? const [])
            if (m is Map)
              AnimatorBlendMotion.fromJson(m.cast<String, dynamic>()),
        ],
      );

  /// This tree as JSON: `type` (`1d` or `2d`), `parameter`, `parameterY`
  /// for 2-D, and `motions`.
  Map<String, dynamic> toJson() => {
    'type': type == AnimatorBlendType.twoD ? '2d' : '1d',
    'parameter': parameter,
    if (type == AnimatorBlendType.twoD) 'parameterY': parameterY,
    'motions': [for (final m in motions) m.toJson()],
  };

  /// A copy with the given fields replaced.
  AnimatorBlendTree copyWith({
    AnimatorBlendType? type,
    String? parameter,
    String? parameterY,
    List<AnimatorBlendMotion>? motions,
  }) => AnimatorBlendTree(
    type: type ?? this.type,
    parameter: parameter ?? this.parameter,
    parameterY: parameterY ?? this.parameterY,
    motions: motions ?? this.motions,
  );
}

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

/// A way from one state to another, taken when every condition holds.
class AnimatorTransition {
  /// A transition from [from] — [anyState] for any — to [to], taken when
  /// every one of [conditions] holds; no exit time and priority 0 unless
  /// given.
  const AnimatorTransition({
    required this.from,
    required this.to,
    this.conditions = const [],
    this.hasExitTime = false,
    this.exitTime = 1.0,
    this.priority = 0,
    this.duration = 0,
  });

  /// [from] for a transition that can leave any state.
  static const String anyState = '*';

  /// The state it leaves, or [anyState].
  final String from;

  /// The state it enters. A transition into a state the graph lacks is
  /// never taken.
  final String to;

  /// The tests that must all hold. With none it fires on its exit time —
  /// or, without one, at once.
  final List<AnimatorCondition> conditions;

  /// Wait until the playing clip has reached [exitTime] before leaving. A
  /// transition with no conditions and an exit time is "when it finishes".
  final bool hasExitTime;

  /// How far through the clip, 0–1. One pass for a looping clip.
  final double exitTime;

  /// Among transitions that could fire, the highest goes; ties go to the
  /// one listed first.
  final int priority;

  /// Seconds the old state blends into the new one; 0 cuts. A target that
  /// can't blend (a sprite) always cuts. A format 2 feature.
  final double duration;

  /// Whether it can leave any state ([from] is [anyState]). It is never
  /// taken into the state the animator is already in.
  bool get isFromAny => from == anyState;

  /// Reads [toJson]'s shape. A missing `from` is [anyState], a missing
  /// `to` is empty, and entries of `conditions` that are not maps are
  /// skipped.
  factory AnimatorTransition.fromJson(Map<String, dynamic> json) =>
      AnimatorTransition(
        from: json['from'] as String? ?? anyState,
        to: json['to'] as String? ?? '',
        conditions: [
          for (final c in (json['conditions'] as List?) ?? const [])
            if (c is Map) AnimatorCondition.fromJson(c.cast<String, dynamic>()),
        ],
        hasExitTime: json['hasExitTime'] as bool? ?? false,
        exitTime: (json['exitTime'] as num?)?.toDouble() ?? 1.0,
        priority: _toInt(json['priority'] as num?) ?? 0,
        duration: (json['duration'] as num?)?.toDouble() ?? 0,
      );

  /// This transition as a JSON map: `from`, `to` and `conditions`;
  /// `hasExitTime` and `exitTime` only with an exit time, `priority` only
  /// when not 0.
  Map<String, dynamic> toJson() => {
    'from': from,
    'to': to,
    'conditions': [for (final c in conditions) c.toJson()],
    if (hasExitTime) 'hasExitTime': true,
    if (hasExitTime) 'exitTime': exitTime,
    if (priority != 0) 'priority': priority,
    if (duration > 0) 'duration': duration,
  };

  /// A copy with the given fields replaced; the [conditions] list is
  /// shared, not copied.
  AnimatorTransition copyWith({
    String? from,
    String? to,
    List<AnimatorCondition>? conditions,
    bool? hasExitTime,
    double? exitTime,
    int? priority,
    double? duration,
  }) => AnimatorTransition(
    from: from ?? this.from,
    to: to ?? this.to,
    conditions: conditions ?? this.conditions,
    hasExitTime: hasExitTime ?? this.hasExitTime,
    exitTime: exitTime ?? this.exitTime,
    priority: priority ?? this.priority,
    duration: duration ?? this.duration,
  );
}

/// A whole state machine. Immutable: an editor replaces it.
class AnimatorGraph {
  /// A graph of [states] joined by [transitions] that read [parameters],
  /// starting in [entry]. Empty by default.
  const AnimatorGraph({
    this.parameters = const [],
    this.states = const [],
    this.transitions = const [],
    this.entry = '',
    this.atlasPath = '',
  });

  /// The newest file format version this reads. A graph is written as
  /// version 1 unless it uses a version 2 feature ([usesVersion2]), so
  /// files that don't need the new format stay byte for byte as they were.
  static const int formatVersion = 2;

  /// Whether it uses what version 1 can't hold: a crossfading transition
  /// or a blend tree.
  bool get usesVersion2 =>
      transitions.any((t) => t.duration > 0) ||
      states.any((s) => s.blend != null);

  /// The values its transitions' conditions read.
  final List<AnimatorParameter> parameters;

  /// Its states. The first is where an animator starts when [entry] is
  /// empty.
  final List<AnimatorState> states;

  /// Its transitions. Their order breaks ties of priority.
  final List<AnimatorTransition> transitions;

  /// The state an animator starts in; empty starts in the first.
  final String entry;

  /// The atlas the clips were picked from. A hint for tools — the entity's
  /// own sprite animation says what actually plays.
  final String atlasPath;

  // What a running animator looks up every frame, worked out once per
  // graph. A graph is not changed once made — an editor makes a new one —
  // but a list changed in place under it is noticed by its length.
  static final Expando<_GraphIndex> _indexes = Expando('AnimatorGraph index');

  _GraphIndex get _index {
    final known = _indexes[this];
    if (known != null && known.fits(this)) return known;
    return _indexes[this] = _GraphIndex(this);
  }

  /// The first state called [name], or null.
  AnimatorState? stateNamed(String name) => _index.states[name];

  /// The first parameter called [name], or null.
  AnimatorParameter? parameterNamed(String name) => _index.parameters[name];

  /// The transitions an animator in [state] may take, in the order they are
  /// tried: those from Any State (except into [state] itself), then
  /// [state]'s own; within each, the highest priority first and, among
  /// equals, the one listed first. Only transitions into a state that
  /// exists. Worked out once per state.
  List<AnimatorTransition> transitionsFrom(String state) =>
      _index.from.putIfAbsent(state, () => _order(state));

  List<AnimatorTransition> _order(String state) {
    final all = transitions;
    int rank(int i) => all[i].isFromAny ? 0 : 1;
    final order =
        [
          for (var i = 0; i < all.length; i++)
            if (stateNamed(all[i].to) != null &&
                (all[i].isFromAny ? all[i].to != state : all[i].from == state))
              i,
        ]..sort((a, b) {
          if (rank(a) != rank(b)) return rank(a) - rank(b);
          final byPriority = all[b].priority.compareTo(all[a].priority);
          return byPriority != 0 ? byPriority : a - b;
        });
    return List.unmodifiable([for (final i in order) all[i]]);
  }

  /// Where an animator starts: [entry], else the first state.
  AnimatorState? get entryState =>
      stateNamed(entry) ?? (states.isEmpty ? null : states.first);

  /// What is wrong with this graph, in words an author can act on: its
  /// states and their names, the entry, transitions to and from states that
  /// don't exist or that test missing parameters, and its blend trees and
  /// crossfades. Empty when nothing is.
  List<String> validate() {
    final problems = <String>[];
    final names = <String>{};
    for (final s in states) {
      if (s.name.isEmpty) problems.add('A state has no name.');
      if (!names.add(s.name)) problems.add('Two states are named "${s.name}".');
      final tree = s.blend;
      if (tree == null) continue;
      final axes = [
        tree.parameter,
        if (tree.type == AnimatorBlendType.twoD) tree.parameterY,
      ];
      for (final name in axes) {
        final type = parameterNamed(name)?.type;
        if (type == null) {
          problems.add(
            'State "${s.name}" blends by "$name", which is not a parameter.',
          );
        } else if (type != AnimatorParameterType.float &&
            type != AnimatorParameterType.int) {
          problems.add(
            'State "${s.name}" blends by "$name", which is not a number.',
          );
        }
      }
      if (tree.motions.isEmpty) {
        problems.add('State "${s.name}" has a blend tree with no motions.');
      }
      if (tree.motions.any((m) => m.clip.isEmpty)) {
        problems.add('State "${s.name}" has a blend motion with no clip.');
      }
    }
    if (entry.isNotEmpty && stateNamed(entry) == null) {
      problems.add('The entry state "$entry" does not exist.');
    }
    for (final t in transitions) {
      if (!t.isFromAny && stateNamed(t.from) == null) {
        problems.add('A transition leaves "${t.from}", which does not exist.');
      }
      if (stateNamed(t.to) == null) {
        problems.add('A transition goes to "${t.to}", which does not exist.');
      }
      if (t.conditions.isEmpty && !t.hasExitTime) {
        problems.add(
          '${t.from} → ${t.to} has no conditions and no exit time, so it '
          'fires at once.',
        );
      }
      for (final c in t.conditions) {
        if (parameterNamed(c.parameter) == null) {
          problems.add(
            '${t.from} → ${t.to} tests "${c.parameter}", which is not a '
            'parameter.',
          );
        }
      }
      if (t.duration < 0) {
        problems.add('${t.from} → ${t.to} has a negative duration.');
      }
    }
    return problems;
  }

  /// The version [json] declares; 1 when it declares none, as a hand-made
  /// file may not. Throws a [FormatException] when `version` is not a whole
  /// number from 0 up.
  static int versionOf(Map<String, dynamic> json) =>
      readFormatVersion(json, 'version', kind: 'animator graph', missing: 1);

  /// Reads the `.animator.json` form ([toJson]'s shape). Missing lists are
  /// empty and entries that are not maps are skipped.
  ///
  /// A file declaring a newer version than [formatVersion] throws an
  /// [UnsupportedFormatVersionException] rather than be misread, and a
  /// broken one — a `version` that is not a whole number, a value of the
  /// wrong type such as a number for a state's name — a [FormatException].
  factory AnimatorGraph.fromJson(Map<String, dynamic> json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        'animator graph',
        version,
        formatVersion,
      );
    }
    return readingJson('Animator graph', () => AnimatorGraph._fromJson(json));
  }

  factory AnimatorGraph._fromJson(Map<String, dynamic> json) => AnimatorGraph(
    parameters: [
      for (final p in (json['parameters'] as List?) ?? const [])
        if (p is Map) AnimatorParameter.fromJson(p.cast<String, dynamic>()),
    ],
    states: [
      for (final s in (json['states'] as List?) ?? const [])
        if (s is Map) AnimatorState.fromJson(s.cast<String, dynamic>()),
    ],
    transitions: [
      for (final t in (json['transitions'] as List?) ?? const [])
        if (t is Map) AnimatorTransition.fromJson(t.cast<String, dynamic>()),
    ],
    entry: json['entry'] as String? ?? '',
    atlasPath: json['atlas'] as String? ?? '',
  );

  /// Reads [source], the text of an `.animator.json`, as [fromJson] does.
  /// Throws a [FormatException] when it is not JSON, not a JSON object, or
  /// broken as [fromJson] says (an [UnsupportedFormatVersionException] when
  /// it is from a newer engine).
  factory AnimatorGraph.parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic>) {
      throw FormatException('An animator graph is a JSON object.', source);
    }
    return AnimatorGraph.fromJson(json);
  }

  /// The `.animator.json` form: `version` ([formatVersion]), `atlas` when
  /// set, `entry`, `parameters`, `states` and `transitions`.
  Map<String, dynamic> toJson() => {
    'version': usesVersion2 ? 2 : 1,
    if (atlasPath.isNotEmpty) 'atlas': atlasPath,
    'entry': entry,
    'parameters': [for (final p in parameters) p.toJson()],
    'states': [for (final s in states) s.toJson()],
    'transitions': [for (final t in transitions) t.toJson()],
  };

  /// [toJson] as text indented by two spaces: what an `.animator.json`
  /// file holds.
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// A copy with the given fields replaced; the lists are shared, not
  /// copied.
  AnimatorGraph copyWith({
    List<AnimatorParameter>? parameters,
    List<AnimatorState>? states,
    List<AnimatorTransition>? transitions,
    String? entry,
    String? atlasPath,
  }) => AnimatorGraph(
    parameters: parameters ?? this.parameters,
    states: states ?? this.states,
    transitions: transitions ?? this.transitions,
    entry: entry ?? this.entry,
    atlasPath: atlasPath ?? this.atlasPath,
  );
}

/// A graph's lookups by name, and the order its transitions are tried in.
class _GraphIndex {
  _GraphIndex(AnimatorGraph graph)
    : _states = graph.states.length,
      _parameters = graph.parameters.length,
      _transitions = graph.transitions.length {
    for (final state in graph.states) {
      states.putIfAbsent(state.name, () => state);
    }
    for (final parameter in graph.parameters) {
      parameters.putIfAbsent(parameter.name, () => parameter);
    }
  }

  final int _states;
  final int _parameters;
  final int _transitions;
  final Map<String, AnimatorState> states = {};
  final Map<String, AnimatorParameter> parameters = {};
  final Map<String, List<AnimatorTransition>> from = {};

  bool fits(AnimatorGraph graph) =>
      graph.states.length == _states &&
      graph.parameters.length == _parameters &&
      graph.transitions.length == _transitions;
}
