/// An animator graph's parameters: the values its conditions read.
library;

import '../foundation/json_reading.dart';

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
    AnimatorParameterType.int => finiteInt(asNumber(defaultValue)) ?? 0,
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
