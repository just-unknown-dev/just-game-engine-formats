/// What a state says while it plays: events at a moment of its clip, and
/// windows that are open for a stretch of it. Format 3 features.
library;

/// A name sent when a state's clip passes a moment of it — a footstep, the
/// frame a sword lands. Every pass of a looping clip sends it again.
class AnimatorEvent {
  /// [name], sent when the state's clip passes [at].
  const AnimatorEvent({required this.name, this.at = 0, this.signal = false});

  /// What is sent.
  final String name;

  /// How far through the clip, 0–1, by the state's own clock (so it is the
  /// same moment whichever layer is shown, and whatever the clip's length).
  final double at;

  /// Whether it also goes out on the engine's named signals, which start
  /// timelines and anything else listening by name. Off, it is heard only
  /// by what listens to the animator.
  final bool signal;

  /// Reads [toJson]'s shape; a missing `name` is empty.
  factory AnimatorEvent.fromJson(Map<String, dynamic> json) => AnimatorEvent(
    name: json['name'] as String? ?? '',
    at: (json['at'] as num?)?.toDouble() ?? 0,
    signal: json['signal'] as bool? ?? false,
  );

  /// This event as JSON: `name`, with `at` when not 0 and `signal` when on.
  Map<String, dynamic> toJson() => {
    'name': name,
    if (at != 0) 'at': at,
    if (signal) 'signal': true,
  };

  /// A copy with the given fields replaced.
  AnimatorEvent copyWith({String? name, double? at, bool? signal}) =>
      AnimatorEvent(
        name: name ?? this.name,
        at: at ?? this.at,
        signal: signal ?? this.signal,
      );
}

/// A stretch of a state's clip that is open while the clip is inside it —
/// "the hit box is live from 0.3 to 0.5", "can cancel into a roll".
/// Unreal's notify states.
class AnimatorWindow {
  /// [name], open while the clip is between [from] and [to].
  const AnimatorWindow({required this.name, this.from = 0, this.to = 1});

  /// What it is called; game code asks whether it is open by name.
  final String name;

  /// Where it opens, 0–1 through the clip.
  final double from;

  /// Where it closes, 0–1 through the clip; above [from].
  final double to;

  /// Whether it is open at [progress], 0–1 through one pass of the clip.
  bool isOpenAt(double progress) => progress >= from && progress < to;

  /// Reads [toJson]'s shape; a missing `name` is empty.
  factory AnimatorWindow.fromJson(Map<String, dynamic> json) => AnimatorWindow(
    name: json['name'] as String? ?? '',
    from: (json['from'] as num?)?.toDouble() ?? 0,
    to: (json['to'] as num?)?.toDouble() ?? 1,
  );

  /// This window as JSON: `name`, `from` and `to`.
  Map<String, dynamic> toJson() => {'name': name, 'from': from, 'to': to};

  /// A copy with the given fields replaced.
  AnimatorWindow copyWith({String? name, double? from, double? to}) =>
      AnimatorWindow(
        name: name ?? this.name,
        from: from ?? this.from,
        to: to ?? this.to,
      );
}
