/// Blend trees: a state playing several clips weighted by parameters.
library;

import 'dart:math' as math;

import '../skeleton/clip_ref.dart';

/// How a blend tree places its motions.
enum AnimatorBlendType {
  /// Along one parameter: each motion at a threshold.
  oneD,

  /// Over two parameters: each motion at a point.
  twoD,
}

/// How a blend tree turns its parameters into weights. A format 3 field:
/// [inverseDistance] is what every tree did before it.
enum AnimatorBlendMode {
  /// 1-D: shared linearly between the two neighbouring thresholds. 2-D: by
  /// inverse squared distance to each motion's point.
  inverseDistance,

  /// 2-D, for motions that each stand for one direction (forward, left,
  /// back, right…) around an optional motion at the centre (idle): the two
  /// directions either side of the point share it, and the centre takes
  /// what is left inside them.
  simpleDirectional,

  /// 2-D, for motions placed by direction *and* speed (walk and run
  /// forward, walk and run left…): gradient band interpolation in polar
  /// space, so a motion's weight follows the angle as well as the distance.
  freeformDirectional,

  /// 2-D, for motions that don't stand for directions (lean and aim, say):
  /// gradient band interpolation in plain x/y.
  freeformCartesian,

  /// Each motion weighted by a parameter of its own
  /// ([AnimatorBlendMotion.parameter]), for faces and layered poses; the
  /// weights are then made to sum to 1.
  direct;

  /// Whether it places motions over two parameters.
  bool get isTwoD =>
      this == simpleDirectional ||
      this == freeformDirectional ||
      this == freeformCartesian;

  /// The mode [raw] names; [inverseDistance] for anything else.
  static AnimatorBlendMode parse(Object? raw) =>
      values.asNameMap()[raw] ?? inverseDistance;
}

/// One clip of a blend tree, and where it sits.
class AnimatorBlendMotion {
  /// [clip] at [threshold] (1-D) or at ([x], [y]) (2-D), played at [speed];
  /// or, with [tree], a whole tree of its own in that place.
  const AnimatorBlendMotion({
    this.clip = '',
    this.threshold = 0,
    this.x = 0,
    this.y = 0,
    this.speed = 1.0,
    this.tree,
    this.parameter = '',
    this.mirror = false,
  });

  /// The clip. Ignored when [tree] is set.
  final String clip;

  /// Whether its clip — or its nested [tree]'s — plays with left and right
  /// swapped: a strafe left made from a strafe right.
  final bool mirror;

  /// Where it sits on a 1-D tree's parameter.
  final double threshold;

  /// Where it sits on a 2-D tree's first parameter.
  final double x;

  /// Where it sits on a 2-D tree's second parameter.
  final double y;

  /// How fast it plays; 1 is as authored. A nested [tree]'s motions play
  /// at their own speed times this.
  final double speed;

  /// A blend tree in this motion's place, blended as one motion: a 1-D
  /// walk-to-run tree at each direction of a 2-D one, say. A format 3
  /// feature.
  final AnimatorBlendTree? tree;

  /// For an [AnimatorBlendMode.direct] tree, the parameter whose value is
  /// this motion's weight. A format 3 feature.
  final String parameter;

  /// Reads [toJson]'s shape.
  factory AnimatorBlendMotion.fromJson(Map<String, dynamic> json) =>
      AnimatorBlendMotion(
        clip: json['clip'] as String? ?? '',
        threshold: (json['threshold'] as num?)?.toDouble() ?? 0,
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
        tree: json['tree'] is Map
            ? AnimatorBlendTree.fromJson(
                (json['tree'] as Map).cast<String, dynamic>(),
              )
            : null,
        parameter: json['parameter'] as String? ?? '',
        mirror: json['mirror'] as bool? ?? false,
      );

  /// This motion as JSON: `clip` always (empty for a nested tree); the rest
  /// when not zero (or 1 for `speed`), `tree` and `parameter` when set.
  Map<String, dynamic> toJson() => {
    'clip': clip,
    if (threshold != 0) 'threshold': threshold,
    if (x != 0) 'x': x,
    if (y != 0) 'y': y,
    if (speed != 1.0) 'speed': speed,
    if (parameter.isNotEmpty) 'parameter': parameter,
    if (mirror) 'mirror': true,
    if (tree != null) 'tree': tree!.toJson(),
  };

  /// A copy with the given fields replaced; [clearTree] takes the nested
  /// tree away.
  AnimatorBlendMotion copyWith({
    String? clip,
    double? threshold,
    double? x,
    double? y,
    double? speed,
    AnimatorBlendTree? tree,
    bool clearTree = false,
    String? parameter,
    bool? mirror,
  }) => AnimatorBlendMotion(
    clip: clip ?? this.clip,
    threshold: threshold ?? this.threshold,
    x: x ?? this.x,
    y: y ?? this.y,
    speed: speed ?? this.speed,
    tree: clearTree ? null : tree ?? this.tree,
    parameter: parameter ?? this.parameter,
    mirror: mirror ?? this.mirror,
  );
}

/// One clip a blend tree plays, after nested trees are taken apart: its
/// share of the whole tree and the speed it plays at.
class AnimatorBlendLeaf {
  /// [clip] at [weight] of the tree, played at [speed].
  const AnimatorBlendLeaf(this.clip, this.weight, this.speed);

  /// The clip.
  final String clip;

  /// Its share, 0–1; a tree's leaves sum to 1 (or to 0, for a tree with no
  /// clips).
  final double weight;

  /// How fast it plays: its motion's speed times every enclosing one's.
  final double speed;
}

/// A state that plays several clips at once, weighted by parameters: walk
/// to run by speed (1-D), or strafing in eight directions (2-D). A target
/// that can't blend (a sprite) plays the heaviest motion.
class AnimatorBlendTree {
  /// A tree of [motions] placed along [parameter] (and [parameterY] for
  /// [AnimatorBlendType.twoD]), weighted by [mode].
  const AnimatorBlendTree({
    this.type = AnimatorBlendType.oneD,
    this.parameter = '',
    this.parameterY = '',
    this.motions = const [],
    this.mode = AnimatorBlendMode.inverseDistance,
  });

  /// Nested trees deeper than this are read as single motions with no clip.
  static const int maxDepth = 8;

  /// One or two parameters.
  final AnimatorBlendType type;

  /// The parameter motions are placed along (the x of a 2-D tree). Unused
  /// by a [AnimatorBlendMode.direct] tree.
  final String parameter;

  /// A 2-D tree's second parameter.
  final String parameterY;

  /// The clips, or nested trees.
  final List<AnimatorBlendMotion> motions;

  /// How the parameters become weights. A format 3 field when not
  /// [AnimatorBlendMode.inverseDistance].
  final AnimatorBlendMode mode;

  /// Whether it is laid out over two parameters: a 2-D type or mode.
  bool get isTwoD =>
      mode != AnimatorBlendMode.direct &&
      (type == AnimatorBlendType.twoD || mode.isTwoD);

  /// The parameters it reads: its axes, or a direct tree's per-motion
  /// parameters, and those of its nested trees. Each once.
  Set<String> get parameters {
    final out = <String>{};
    void visit(AnimatorBlendTree t, int depth) {
      if (depth > maxDepth) return;
      if (t.mode == AnimatorBlendMode.direct) {
        for (final m in t.motions) {
          if (m.parameter.isNotEmpty) out.add(m.parameter);
        }
      } else {
        if (t.parameter.isNotEmpty) out.add(t.parameter);
        if (t.isTwoD && t.parameterY.isNotEmpty) out.add(t.parameterY);
      }
      for (final m in t.motions) {
        if (m.tree != null) visit(m.tree!, depth + 1);
      }
    }

    visit(this, 0);
    return out;
  }

  /// The format version it needs: 3 with a mode, a nested tree or a direct
  /// motion's parameter; else 2 (a blend tree is a format 2 feature).
  int get neededVersion {
    if (mode != AnimatorBlendMode.inverseDistance) return 3;
    for (final m in motions) {
      if (m.tree != null || m.parameter.isNotEmpty) return 3;
    }
    return 2;
  }

  /// Each motion's weight for parameter values [x] (and [y]); they sum to
  /// 1. A direct tree reads [x] for every motion: use [weightsOf] for it.
  List<double> weights(double x, [double y = 0]) =>
      weightsOf((name) => name == parameterY && name != parameter ? y : x);

  /// Each motion's weight, reading each parameter's value from [read]; they
  /// sum to 1 (to 0 only with no motions).
  ///
  /// - 1-D: the two motions around the value share it linearly (the end
  ///   ones past either end).
  /// - 2-D by [AnimatorBlendMode.inverseDistance]: by inverse squared
  ///   distance, a motion exactly at the point taking it all.
  /// - [AnimatorBlendMode.simpleDirectional]: the two directions either side
  ///   share the point; the centre motion, if any, what is left inside.
  /// - the freeform modes: gradient band interpolation (Johansen, 2009).
  /// - [AnimatorBlendMode.direct]: each motion its parameter's value (below
  ///   0 is 0), scaled to sum to 1; with every value 0, the first motion.
  List<double> weightsOf(double Function(String parameter) read) {
    final n = motions.length;
    final out = List<double>.filled(n, 0);
    if (n == 0) return out;
    if (n == 1) return out..[0] = 1;
    if (mode == AnimatorBlendMode.direct) {
      var sum = 0.0;
      for (var i = 0; i < n; i++) {
        final p = motions[i].parameter;
        final v = p.isEmpty ? 0.0 : read(p);
        out[i] = v.isFinite && v > 0 ? v : 0;
        sum += out[i];
      }
      if (sum <= 0) return out..[0] = 1;
      for (var i = 0; i < n; i++) {
        out[i] /= sum;
      }
      return out;
    }
    if (!isTwoD) return _oneD(read(parameter), out);
    final x = read(parameter), y = read(parameterY);
    return switch (mode) {
      AnimatorBlendMode.simpleDirectional => _simpleDirectional(x, y, out),
      AnimatorBlendMode.freeformDirectional => _gradientBand(
        x,
        y,
        out,
        polar: true,
      ),
      AnimatorBlendMode.freeformCartesian => _gradientBand(
        x,
        y,
        out,
        polar: false,
      ),
      _ => _inverseDistance(x, y, out),
    };
  }

  List<double> _oneD(double x, List<double> out) {
    final n = motions.length;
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

  List<double> _inverseDistance(double x, double y, List<double> out) {
    final n = motions.length;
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

  static const double _tiny = 1e-9;

  List<double> _simpleDirectional(double x, double y, List<double> out) {
    final n = motions.length;
    int? centre;
    final around = <int>[];
    for (var i = 0; i < n; i++) {
      final m = motions[i];
      if (m.x * m.x + m.y * m.y < _tiny) {
        centre ??= i;
      } else {
        around.add(i);
      }
    }
    if (x * x + y * y < _tiny) {
      if (centre != null) return out..[centre] = 1;
      return _inverseDistance(x, y, out);
    }
    if (around.isEmpty) return out..[centre!] = 1;
    if (around.length == 1) {
      // One direction: it and the centre share the point along it.
      final m = motions[around.first];
      final len2 = m.x * m.x + m.y * m.y;
      final t = ((x * m.x + y * m.y) / len2).clamp(0.0, 1.0);
      if (centre == null) return out..[around.first] = 1;
      out[around.first] = t;
      out[centre] = 1 - t;
      return out;
    }
    // The two directions either side of the point, by angle.
    final angle = math.atan2(y, x);
    double angleOf(int i) => math.atan2(motions[i].y, motions[i].x);
    double ahead(double from, double to) {
      var d = to - from;
      while (d < 0) {
        d += 2 * math.pi;
      }
      while (d >= 2 * math.pi) {
        d -= 2 * math.pi;
      }
      return d;
    }

    var left = around.first, right = around.first;
    var leftGap = double.infinity, rightGap = double.infinity;
    for (final i in around) {
      final ccw = ahead(angle, angleOf(i));
      final cw = ahead(angleOf(i), angle);
      if (ccw < leftGap) {
        leftGap = ccw;
        left = i;
      }
      if (cw < rightGap) {
        rightGap = cw;
        right = i;
      }
    }
    if (left == right) {
      // On a direction: it and the centre share the point along it.
      final m = motions[left];
      final t = ((x * m.x + y * m.y) / (m.x * m.x + m.y * m.y)).clamp(0.0, 1.0);
      if (centre == null || t >= 1) return out..[left] = 1;
      out[left] = t;
      out[centre] = 1 - t;
      return out;
    }
    // Solve point = a·right + b·left.
    final r = motions[right], l = motions[left];
    final det = r.x * l.y - r.y * l.x;
    if (det.abs() < _tiny) return _inverseDistance(x, y, out);
    var a = (x * l.y - y * l.x) / det;
    var b = (r.x * y - r.y * x) / det;
    a = math.max(0, a);
    b = math.max(0, b);
    final sum = a + b;
    if (sum <= _tiny) return _inverseDistance(x, y, out);
    if (sum < 1 && centre != null) {
      out[right] = a;
      out[left] = b;
      out[centre] = 1 - sum;
      return out;
    }
    out[right] = a / sum;
    out[left] = b / sum;
    return out;
  }

  /// Gradient band interpolation: each motion's influence falls from 1 at
  /// its own point to 0 at every other's, along the line to it — in polar
  /// space (by length and angle) for [polar], else in x/y. The smallest
  /// influence over the others is the motion's, and they are scaled to sum
  /// to 1.
  List<double> _gradientBand(
    double x,
    double y,
    List<double> out, {
    required bool polar,
  }) {
    final n = motions.length;
    // How far the angle counts against the length, in polar space.
    const angleScale = 2.0;
    double lengthOf(double a, double b) => math.sqrt(a * a + b * b);
    double signedAngle(double ax, double ay, double bx, double by) {
      if (lengthOf(ax, ay) < _tiny || lengthOf(bx, by) < _tiny) return 0;
      return math.atan2(ax * by - ay * bx, ax * bx + ay * by);
    }

    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      final pi = motions[i];
      var influence = double.infinity;
      for (var j = 0; j < n; j++) {
        if (j == i) continue;
        final pj = motions[j];
        double ijx, ijy, ipx, ipy;
        if (polar) {
          final li = lengthOf(pi.x, pi.y), lj = lengthOf(pj.x, pj.y);
          final lp = lengthOf(x, y);
          final mean = (li + lj) / 2;
          final scale = mean < _tiny ? 1.0 : 1 / mean;
          ijx = (lj - li) * scale;
          ijy = signedAngle(pi.x, pi.y, pj.x, pj.y) * angleScale;
          ipx = (lp - li) * scale;
          ipy = signedAngle(pi.x, pi.y, x, y) * angleScale;
        } else {
          ijx = pj.x - pi.x;
          ijy = pj.y - pi.y;
          ipx = x - pi.x;
          ipy = y - pi.y;
        }
        final len2 = ijx * ijx + ijy * ijy;
        if (len2 < _tiny) continue; // two motions in one place
        final h = 1 - (ipx * ijx + ipy * ijy) / len2;
        if (h < influence) influence = h;
      }
      if (influence == double.infinity) influence = 1;
      out[i] = math.max(0, influence);
      sum += out[i];
    }
    if (sum <= _tiny) return _inverseDistance(x, y, out);
    for (var i = 0; i < n; i++) {
      out[i] /= sum;
    }
    return out;
  }

  /// The clips this tree plays, nested trees taken apart: each with its
  /// share of the whole and its speed. A nested tree deeper than
  /// [maxDepth] counts as a motion with no clip.
  ///
  /// With [all], every clip it can play is there, in the same order
  /// whatever the parameters, those out of play at weight 0 — what a
  /// player that blends a fixed list of clips wants. With [mirror], every
  /// clip plays the other way round from how its motion says
  /// ([ClipRef.mirrorKey]).
  List<AnimatorBlendLeaf> leaves(
    double Function(String parameter) read, {
    bool all = false,
    bool mirror = false,
  }) {
    final out = <AnimatorBlendLeaf>[];
    void visit(
      AnimatorBlendTree t,
      double weight,
      double speed,
      int depth,
      bool mirrored,
    ) {
      final w = t.weightsOf(read);
      for (var i = 0; i < t.motions.length; i++) {
        final share = weight * w[i];
        if (share <= 0 && !all) continue;
        final m = t.motions[i];
        final nested = m.tree;
        final flip = mirrored != m.mirror;
        if (nested != null && depth < maxDepth) {
          visit(nested, share, speed * m.speed, depth + 1, flip);
        } else if (nested == null && m.clip.isNotEmpty) {
          out.add(
            AnimatorBlendLeaf(
              flip ? ClipRef.mirrorKey(m.clip) : m.clip,
              share,
              speed * m.speed,
            ),
          );
        }
      }
    }

    visit(this, 1, 1, 0, mirror);
    return out;
  }

  /// Every clip it can play as it plays it: [clips], each mirrored where
  /// its motions (or [mirror]) say.
  Set<String> playedClips({bool mirror = false}) {
    final out = <String>{};
    void visit(AnimatorBlendTree t, int depth, bool mirrored) {
      for (final m in t.motions) {
        final flip = mirrored != m.mirror;
        if (m.tree != null) {
          if (depth < maxDepth) visit(m.tree!, depth + 1, flip);
        } else if (m.clip.isNotEmpty) {
          out.add(flip ? ClipRef.mirrorKey(m.clip) : m.clip);
        }
      }
    }

    visit(this, 0, mirror);
    return out;
  }

  /// Every clip it can play, nested trees' too, each once.
  Set<String> get clips {
    final out = <String>{};
    void visit(AnimatorBlendTree t, int depth) {
      for (final m in t.motions) {
        if (m.tree != null) {
          if (depth < maxDepth) visit(m.tree!, depth + 1);
        } else if (m.clip.isNotEmpty) {
          out.add(m.clip);
        }
      }
    }

    visit(this, 0);
    return out;
  }

  /// A copy with [rename] applied to every parameter it reads, nested
  /// trees' included.
  AnimatorBlendTree renameParameters(String Function(String) rename) =>
      copyWith(
        parameter: parameter.isEmpty ? parameter : rename(parameter),
        parameterY: parameterY.isEmpty ? parameterY : rename(parameterY),
        motions: [
          for (final m in motions)
            m.copyWith(
              parameter: m.parameter.isEmpty
                  ? m.parameter
                  : rename(m.parameter),
              tree: m.tree?.renameParameters(rename),
            ),
        ],
      );

  /// A copy with every clip [map] gives, nested trees' included.
  AnimatorBlendTree mapClips(String Function(String clip) map) => copyWith(
    motions: [
      for (final m in motions)
        m.tree != null
            ? m.copyWith(tree: m.tree!.mapClips(map))
            : m.copyWith(clip: m.clip.isEmpty ? m.clip : map(m.clip)),
    ],
  );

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
        mode: AnimatorBlendMode.parse(json['mode']),
      );

  /// This tree as JSON: `type` (`1d` or `2d`), `mode` when not
  /// [AnimatorBlendMode.inverseDistance], `parameter`, `parameterY` for
  /// 2-D, and `motions`.
  Map<String, dynamic> toJson() => {
    'type': type == AnimatorBlendType.twoD ? '2d' : '1d',
    if (mode != AnimatorBlendMode.inverseDistance) 'mode': mode.name,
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
    AnimatorBlendMode? mode,
  }) => AnimatorBlendTree(
    type: type ?? this.type,
    parameter: parameter ?? this.parameter,
    parameterY: parameterY ?? this.parameterY,
    motions: motions ?? this.motions,
    mode: mode ?? this.mode,
  );
}
