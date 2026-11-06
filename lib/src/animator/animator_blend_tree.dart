/// Blend trees: a state playing several clips weighted by parameters.
library;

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
