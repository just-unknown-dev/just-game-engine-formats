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
        priority: finiteInt(json['priority'] as num?) ?? 0,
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
