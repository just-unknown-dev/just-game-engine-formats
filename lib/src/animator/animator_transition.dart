/// An animator graph's transitions and the conditions they test.
library;

import '../foundation/json_reading.dart';
import 'animator_parameter.dart';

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

/// How long a transition's crossfade is measured in.
enum AnimatorDurationMode {
  /// Seconds.
  seconds,

  /// A fraction of the clip being left (1 is one pass of it).
  normalized;

  /// The mode [raw] names; [seconds] for anything else.
  static AnimatorDurationMode parse(Object? raw) =>
      values.asNameMap()[raw] ?? seconds;
}

/// The shape of a crossfade: how the new state's weight rises over it.
enum AnimatorCurve {
  /// Evenly.
  linear,

  /// Slowly at first.
  easeIn,

  /// Slowly at the end.
  easeOut,

  /// Slowly at both ends.
  easeInOut;

  /// The weight, 0–1, at [t], 0–1 through the crossfade.
  double at(double t) {
    final x = t.clamp(0.0, 1.0);
    return switch (this) {
      linear => x,
      easeIn => x * x,
      easeOut => 1 - (1 - x) * (1 - x),
      easeInOut => x * x * (3 - 2 * x),
    };
  }

  /// The curve [raw] names; [linear] for anything else.
  static AnimatorCurve parse(Object? raw) => values.asNameMap()[raw] ?? linear;
}

/// Which transitions may cut a crossfade short. Unity's interruption
/// source.
enum AnimatorInterruption {
  /// What a graph did before this was a setting, and what a transition
  /// that doesn't say gets: the new state's transitions and Any State's may
  /// cut in, the old state's may not.
  legacy,

  /// Nothing cuts in: the crossfade plays out.
  none,

  /// The old state's transitions.
  current,

  /// The new state's transitions.
  next,

  /// The old state's, then the new state's.
  currentThenNext,

  /// The new state's, then the old state's.
  nextThenCurrent;

  /// The setting [raw] names; [legacy] for anything else.
  static AnimatorInterruption parse(Object? raw) =>
      values.asNameMap()[raw] ?? legacy;
}

/// A way from one state to another, taken when every condition holds.
class AnimatorTransition {
  /// A transition from [from] — [anyState] for any — to [to], taken when
  /// every one of [conditions] holds; no exit time and priority 0 unless
  /// given.
  const AnimatorTransition({
    required this.from,
    this.to = '',
    this.conditions = const [],
    this.hasExitTime = false,
    this.exitTime = 1.0,
    this.priority = 0,
    this.duration = 0,
    this.toExit = false,
    this.offset = 0,
    this.durationMode = AnimatorDurationMode.seconds,
    this.curve = AnimatorCurve.linear,
    this.mute = false,
    this.solo = false,
    this.exitEveryLoop = false,
    this.interruption = AnimatorInterruption.legacy,
    this.orderedInterruption = true,
    this.canTransitionToSelf = false,
  });

  /// [from] for a transition that can leave any state.
  static const String anyState = '*';

  /// The state it leaves, or [anyState]. In a machine with sub-machines,
  /// conduits or aliases, any of those by name too.
  final String from;

  /// The state it enters. A transition into a state the graph lacks is
  /// never taken. In a machine with sub-machines, a sub-machine (entered
  /// by its entry), a conduit, or a state inside a sub-machine by its path
  /// (`Locomotion/run`). Ignored when [toExit].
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

  /// How long the old state blends into the new one, in seconds unless
  /// [durationMode] says otherwise; 0 cuts. A target that can't blend (a
  /// sprite) always cuts. A format 2 feature.
  final double duration;

  /// Leaves the machine it is in through its Exit, instead of going to
  /// [to]: the parent machine's transitions from this machine are tried,
  /// else the parent's entry. A format 3 feature.
  final bool toExit;

  /// Where in its clip the new state starts, 0–1. A format 3 feature.
  final double offset;

  /// What [duration] is measured in. A format 3 feature.
  final AnimatorDurationMode durationMode;

  /// How the crossfade's weight rises. A format 3 feature.
  final AnimatorCurve curve;

  /// Never taken, while kept in the graph. A format 3 feature.
  final bool mute;

  /// While any transition from a state is solo, only solo ones are taken
  /// from it. A format 3 feature.
  final bool solo;

  /// The exit time is a moment of every pass of a looping clip (Unity's
  /// rule) rather than one reached once and held: the transition waits for
  /// the next pass to reach it. A format 3 feature.
  final bool exitEveryLoop;

  /// Which transitions may cut its crossfade short. A format 3 feature.
  final AnimatorInterruption interruption;

  /// With [interruption] from the old state, only transitions tried before
  /// this one may cut in. A format 3 feature (off is the setting).
  final bool orderedInterruption;

  /// From Any State (or an alias), may enter the state the animator is
  /// already in, starting it again. A format 3 feature.
  final bool canTransitionToSelf;

  /// Whether it can leave any state ([from] is [anyState]). It is never
  /// taken into the state the animator is already in unless
  /// [canTransitionToSelf].
  bool get isFromAny => from == anyState;

  /// The format version it needs: 3 with any format 3 field, 2 with a
  /// crossfade, else 1.
  int get neededVersion {
    if (toExit ||
        offset != 0 ||
        durationMode != AnimatorDurationMode.seconds ||
        curve != AnimatorCurve.linear ||
        mute ||
        solo ||
        exitEveryLoop ||
        interruption != AnimatorInterruption.legacy ||
        !orderedInterruption ||
        canTransitionToSelf) {
      return 3;
    }
    return duration > 0 ? 2 : 1;
  }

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
        priority: finiteInt(json['priority'] as num?) ?? 0,
        duration: (json['duration'] as num?)?.toDouble() ?? 0,
        toExit: json['toExit'] as bool? ?? false,
        offset: (json['offset'] as num?)?.toDouble() ?? 0,
        durationMode: AnimatorDurationMode.parse(json['durationMode']),
        curve: AnimatorCurve.parse(json['curve']),
        mute: json['mute'] as bool? ?? false,
        solo: json['solo'] as bool? ?? false,
        exitEveryLoop: json['exitEveryLoop'] as bool? ?? false,
        interruption: AnimatorInterruption.parse(json['interruption']),
        orderedInterruption: json['orderedInterruption'] as bool? ?? true,
        canTransitionToSelf: json['canTransitionToSelf'] as bool? ?? false,
      );

  /// This transition as a JSON map: `from`, `to` and `conditions`;
  /// `hasExitTime` and `exitTime` only with an exit time, `priority` only
  /// when not 0, and every other field only when not the default.
  Map<String, dynamic> toJson() => {
    'from': from,
    'to': to,
    if (toExit) 'toExit': true,
    'conditions': [for (final c in conditions) c.toJson()],
    if (hasExitTime) 'hasExitTime': true,
    if (hasExitTime) 'exitTime': exitTime,
    if (exitEveryLoop) 'exitEveryLoop': true,
    if (priority != 0) 'priority': priority,
    if (duration > 0) 'duration': duration,
    if (durationMode != AnimatorDurationMode.seconds)
      'durationMode': durationMode.name,
    if (curve != AnimatorCurve.linear) 'curve': curve.name,
    if (offset != 0) 'offset': offset,
    if (interruption != AnimatorInterruption.legacy)
      'interruption': interruption.name,
    if (!orderedInterruption) 'orderedInterruption': false,
    if (canTransitionToSelf) 'canTransitionToSelf': true,
    if (mute) 'mute': true,
    if (solo) 'solo': true,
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
    bool? toExit,
    double? offset,
    AnimatorDurationMode? durationMode,
    AnimatorCurve? curve,
    bool? mute,
    bool? solo,
    bool? exitEveryLoop,
    AnimatorInterruption? interruption,
    bool? orderedInterruption,
    bool? canTransitionToSelf,
  }) => AnimatorTransition(
    from: from ?? this.from,
    to: to ?? this.to,
    conditions: conditions ?? this.conditions,
    hasExitTime: hasExitTime ?? this.hasExitTime,
    exitTime: exitTime ?? this.exitTime,
    priority: priority ?? this.priority,
    duration: duration ?? this.duration,
    toExit: toExit ?? this.toExit,
    offset: offset ?? this.offset,
    durationMode: durationMode ?? this.durationMode,
    curve: curve ?? this.curve,
    mute: mute ?? this.mute,
    solo: solo ?? this.solo,
    exitEveryLoop: exitEveryLoop ?? this.exitEveryLoop,
    interruption: interruption ?? this.interruption,
    orderedInterruption: orderedInterruption ?? this.orderedInterruption,
    canTransitionToSelf: canTransitionToSelf ?? this.canTransitionToSelf,
  );
}

/// A way out of a machine's Entry: where the machine starts when it is
/// entered and these conditions hold, before falling back to its entry
/// state. A format 3 feature.
class AnimatorEntryTransition {
  /// Enter [to] when every one of [conditions] holds.
  const AnimatorEntryTransition({
    required this.to,
    this.conditions = const [],
    this.priority = 0,
  });

  /// The state, sub-machine or conduit entered, by name (or a path into a
  /// sub-machine).
  final String to;

  /// The tests that must all hold.
  final List<AnimatorCondition> conditions;

  /// Tried highest first; ties go to the one listed first.
  final int priority;

  /// Reads [toJson]'s shape.
  factory AnimatorEntryTransition.fromJson(Map<String, dynamic> json) =>
      AnimatorEntryTransition(
        to: json['to'] as String? ?? '',
        conditions: [
          for (final c in (json['conditions'] as List?) ?? const [])
            if (c is Map) AnimatorCondition.fromJson(c.cast<String, dynamic>()),
        ],
        priority: finiteInt(json['priority'] as num?) ?? 0,
      );

  /// This entry transition as JSON: `to`, `conditions`, and `priority`
  /// when not 0.
  Map<String, dynamic> toJson() => {
    'to': to,
    'conditions': [for (final c in conditions) c.toJson()],
    if (priority != 0) 'priority': priority,
  };

  /// A copy with the given fields replaced.
  AnimatorEntryTransition copyWith({
    String? to,
    List<AnimatorCondition>? conditions,
    int? priority,
  }) => AnimatorEntryTransition(
    to: to ?? this.to,
    conditions: conditions ?? this.conditions,
    priority: priority ?? this.priority,
  );
}
