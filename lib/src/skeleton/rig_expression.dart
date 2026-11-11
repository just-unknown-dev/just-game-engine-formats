/// Expressions in a rig: named sets of face shapes.
library;

/// A named set of morph target weights — `happy`, `blink`, `aa` — that a
/// face is set to all at once, as VRM's expressions are: each target, by
/// name, to its weight.
final class RigExpression {
  /// The expression [name], setting each of [weights]' targets.
  const RigExpression({required this.name, this.weights = const {}});

  /// What it is called: a morph targets component shows it by name.
  final String name;

  /// Each target's weight in it, 0–1, by the target's name.
  final Map<String, double> weights;

  /// Reads [toJson]'s shape; weights that are not numbers are left out.
  factory RigExpression.fromJson(Map<String, dynamic> json) => RigExpression(
    name: json['name'] as String? ?? '',
    weights: {
      for (final e in ((json['weights'] as Map?) ?? const {}).entries)
        if (e.value is num) '${e.key}': (e.value as num).toDouble(),
    },
  );

  /// This expression as JSON.
  Map<String, dynamic> toJson() => {'name': name, 'weights': weights};

  /// A copy with the given fields replaced.
  RigExpression copyWith({String? name, Map<String, double>? weights}) =>
      RigExpression(name: name ?? this.name, weights: weights ?? this.weights);

  @override
  bool operator ==(Object other) {
    if (other is! RigExpression ||
        other.name != name ||
        other.weights.length != weights.length) {
      return false;
    }
    for (final e in weights.entries) {
      if (other.weights[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAllUnordered([
      for (final e in weights.entries) Object.hash(e.key, e.value),
    ]),
  );
}
