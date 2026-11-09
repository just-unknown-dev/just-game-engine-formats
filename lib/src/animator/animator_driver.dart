/// Parameter drivers: a state setting the graph's own parameters as it is
/// entered or left. A format 3 feature.
library;

import 'dart:math' as math;

import 'animator_parameter.dart';

/// What a driver does to its parameter.
enum AnimatorDriverOp {
  /// Sets it to the driver's value.
  set,

  /// Adds the driver's value to it (a number; a bool or trigger is set).
  add,

  /// Sets it to a random value between the driver's min and max (a number),
  /// or to true with that chance (`max`, 0–1) for a bool or trigger.
  random,

  /// Copies another parameter's value into it.
  copy;

  /// The op [raw] names; [set] for anything else.
  static AnimatorDriverOp parse(Object? raw) => values.asNameMap()[raw] ?? set;
}

/// When a driver runs.
enum AnimatorDriverWhen {
  /// As its state is entered.
  enter,

  /// As its state is left.
  exit;

  /// The moment [raw] names; [enter] for anything else.
  static AnimatorDriverWhen parse(Object? raw) =>
      values.asNameMap()[raw] ?? enter;
}

/// A state writing one of the graph's parameters as it is entered or left:
/// pick one of three idle variations at random, count combo steps, fire a
/// trigger on the next state. A parameter a binding fills in is written
/// over by the binding the next frame.
class AnimatorDriver {
  /// Writes [parameter] [when] the state is entered (or left), by [op].
  const AnimatorDriver({
    required this.parameter,
    this.op = AnimatorDriverOp.set,
    this.value = 0,
    this.min = 0,
    this.max = 1,
    this.source = '',
    this.when = AnimatorDriverWhen.enter,
  });

  /// The parameter written.
  final String parameter;

  /// What is done to it.
  final AnimatorDriverOp op;

  /// The value set or added: a `num` or a `bool`.
  final Object value;

  /// The lowest a random number can be.
  final double min;

  /// The highest a random number can be; for a bool or trigger, the chance
  /// of true.
  final double max;

  /// The parameter [AnimatorDriverOp.copy] reads.
  final String source;

  /// When it runs.
  final AnimatorDriverWhen when;

  /// The value [parameter], of [type], takes from [current]: [read] gives
  /// another parameter's value (for a copy) and [random] the dice.
  Object apply(
    Object? current,
    AnimatorParameterType type, {
    required Object? Function(String parameter) read,
    math.Random? random,
  }) {
    final isNumber =
        type == AnimatorParameterType.float ||
        type == AnimatorParameterType.int;
    Object fit(Object? v) => switch (type) {
      AnimatorParameterType.float => AnimatorParameter.asNumber(v),
      AnimatorParameterType.int =>
        AnimatorParameter.asNumber(v).isFinite
            ? AnimatorParameter.asNumber(v).round()
            : 0,
      _ => AnimatorParameter.asBool(v),
    };
    switch (op) {
      case AnimatorDriverOp.set:
        return fit(value);
      case AnimatorDriverOp.add:
        if (!isNumber) return fit(value);
        return fit(
          AnimatorParameter.asNumber(current) +
              AnimatorParameter.asNumber(value),
        );
      case AnimatorDriverOp.random:
        final dice = random ?? math.Random();
        if (!isNumber) return dice.nextDouble() < max;
        final lo = math.min(min, max), hi = math.max(min, max);
        if (type == AnimatorParameterType.int) {
          // Whole numbers from lo to hi, both included.
          final a = lo.ceil(), b = hi.floor();
          return b < a ? a : a + dice.nextInt(b - a + 1);
        }
        return lo + dice.nextDouble() * (hi - lo);
      case AnimatorDriverOp.copy:
        return fit(read(source));
    }
  }

  /// Reads [toJson]'s shape. A missing `param` is empty, an unknown `op`
  /// is a set and an unknown `when` is on entering.
  factory AnimatorDriver.fromJson(Map<String, dynamic> json) => AnimatorDriver(
    parameter: json['param'] as String? ?? '',
    op: AnimatorDriverOp.parse(json['op']),
    value: json['value'] as Object? ?? 0,
    min: (json['min'] as num?)?.toDouble() ?? 0,
    max: (json['max'] as num?)?.toDouble() ?? 1,
    source: json['source'] as String? ?? '',
    when: AnimatorDriverWhen.parse(json['when']),
  );

  /// This driver as JSON: `param`, `op` and what the op reads (`value`,
  /// `min`/`max` or `source`); `when` only for leaving.
  Map<String, dynamic> toJson() => {
    'param': parameter,
    'op': op.name,
    if (op == AnimatorDriverOp.set || op == AnimatorDriverOp.add)
      'value': value,
    if (op == AnimatorDriverOp.random) 'min': min,
    if (op == AnimatorDriverOp.random) 'max': max,
    if (op == AnimatorDriverOp.copy) 'source': source,
    if (when != AnimatorDriverWhen.enter) 'when': when.name,
  };

  /// A copy with the given fields replaced.
  AnimatorDriver copyWith({
    String? parameter,
    AnimatorDriverOp? op,
    Object? value,
    double? min,
    double? max,
    String? source,
    AnimatorDriverWhen? when,
  }) => AnimatorDriver(
    parameter: parameter ?? this.parameter,
    op: op ?? this.op,
    value: value ?? this.value,
    min: min ?? this.min,
    max: max ?? this.max,
    source: source ?? this.source,
    when: when ?? this.when,
  );
}
