/// The game code a state runs as it is entered, played and left.
library;

/// One of a state's behaviours: the game code registered under [id] (in
/// the engine's `context.animatorBehaviours`), run with [params] — Unity's
/// StateMachineBehaviour, its settings saved with the state. A format 3
/// feature.
class AnimatorStateBehaviour {
  /// The behaviour [id], with [params].
  const AnimatorStateBehaviour({required this.id, this.params = const {}});

  /// What the behaviour was registered as: `platformer.lockMovement`.
  final String id;

  /// Its settings by name, as JSON values (numbers, bools, strings, lists
  /// and maps of them): what the behaviour's fields say it reads.
  final Map<String, Object?> params;

  /// Reads [toJson]'s shape.
  factory AnimatorStateBehaviour.fromJson(Map<String, dynamic> json) =>
      AnimatorStateBehaviour(
        id: json['id'] as String? ?? '',
        params: {
          for (final e in ((json['params'] as Map?) ?? const {}).entries)
            if (e.key is String) e.key as String: e.value,
        },
      );

  /// `id`, and `params` when there are any.
  Map<String, dynamic> toJson() => {
    'id': id,
    if (params.isNotEmpty) 'params': params,
  };

  /// A copy with the given fields replaced.
  AnimatorStateBehaviour copyWith({String? id, Map<String, Object?>? params}) =>
      AnimatorStateBehaviour(id: id ?? this.id, params: params ?? this.params);
}
