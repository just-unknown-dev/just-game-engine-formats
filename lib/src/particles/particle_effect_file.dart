import 'dart:convert';
import 'dart:math' as math;

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

/// A number chosen at random between [min] and [max] — for each particle,
/// or each burst. Saved as one number when the two are the same, else as
/// `[min, max]`.
final class ParticleRange {
  /// Between [min] and [max]; [min] alone when [max] is not given.
  const ParticleRange(this.min, [double? max]) : max = max ?? min;

  /// The smallest.
  final double min;

  /// The largest.
  final double max;

  /// Whether it is always the same.
  bool get isConstant => min == max;

  /// [t] (0–1) of the way from [min] to [max].
  double at(double t) => min + (max - min) * t;

  /// A copy with the given ends replaced.
  ParticleRange copyWith({double? min, double? max}) =>
      ParticleRange(min ?? this.min, max ?? this.max);

  /// As saved.
  Object toJson() => isConstant ? min : [min, max];

  /// [json] read as a range: a number, or `[min, max]`; [fallback] when
  /// absent.
  static ParticleRange read(Object? json, ParticleRange fallback) {
    if (json == null) return fallback;
    if (json is num) return ParticleRange(json.toDouble());
    if (json is List && json.length == 2) {
      return ParticleRange(
        (json[0] as num).toDouble(),
        (json[1] as num).toDouble(),
      );
    }
    throw FormatException(
      'A range is a number or [min, max], not ${jsonEncode(json)}.',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ParticleRange && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);

  @override
  String toString() => isConstant ? '$min' : '$min..$max';
}

/// A value over a particle's life (0 at birth, 1 at death): [keys] of
/// `(time, value)`, in time order, joined by straight lines and held
/// beyond the first and the last. Saved as `[[t, v], …]`.
final class ParticleCurve {
  /// Through [keys].
  const ParticleCurve(this.keys);

  /// 1 all the way.
  static const ParticleCurve one = ParticleCurve([(0.0, 1.0)]);

  /// From 1 at birth down to 0 at death.
  static const ParticleCurve fadeOut = ParticleCurve([(0.0, 1.0), (1.0, 0.0)]);

  /// `(time, value)`, by time.
  final List<(double, double)> keys;

  /// The value at [t] (0–1).
  double at(double t) {
    final k = keys;
    if (k.isEmpty) return 1;
    if (t <= k.first.$1) return k.first.$2;
    for (var i = 1; i < k.length; i++) {
      final (t1, v1) = k[i];
      if (t <= t1) {
        final (t0, v0) = k[i - 1];
        final span = t1 - t0;
        return span <= 0 ? v1 : v0 + (v1 - v0) * (t - t0) / span;
      }
    }
    return k.last.$2;
  }

  /// Whether it is 1 everywhere.
  bool get isOne => keys.every((k) => k.$2 == 1);

  /// A copy through [keys] when given, put in time order.
  ParticleCurve copyWith({List<(double, double)>? keys}) => ParticleCurve(
    keys == null
        ? this.keys
        : ([...keys]..sort((a, b) => a.$1.compareTo(b.$1))),
  );

  /// As saved.
  List<List<double>> toJson() => [
    for (final (t, v) in keys) [t, v],
  ];

  /// [json] read as a curve: a number (held all the way), or `[[t, v], …]`;
  /// [fallback] when absent.
  static ParticleCurve read(Object? json, ParticleCurve fallback) {
    if (json == null) return fallback;
    if (json is num) return ParticleCurve([(0, json.toDouble())]);
    final keys = <(double, double)>[
      for (final k in json as List)
        (
          ((k as List)[0] as num).toDouble().clamp(0.0, 1.0),
          (k[1] as num).toDouble(),
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return ParticleCurve(keys);
  }

  @override
  bool operator ==(Object other) =>
      other is ParticleCurve &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Colours over time: [keys] of `(time, ARGB)` (32-bit, sRGB, as scenes
/// save colours), in time order, blended in straight lines. Saved as
/// `[[t, "#AARRGGBB"], …]`.
final class ParticleGradient {
  /// Through [keys].
  const ParticleGradient(this.keys);

  /// White all the way.
  static const ParticleGradient white = ParticleGradient([(0.0, 0xFFFFFFFF)]);

  /// `(time, ARGB)`, by time.
  final List<(double, int)> keys;

  /// The colour at [t] (0–1), ARGB.
  int at(double t) {
    final k = keys;
    if (k.isEmpty) return 0xFFFFFFFF;
    if (t <= k.first.$1) return k.first.$2;
    for (var i = 1; i < k.length; i++) {
      final (t1, c1) = k[i];
      if (t <= t1) {
        final (t0, c0) = k[i - 1];
        final span = t1 - t0;
        if (span <= 0) return c1;
        final f = (t - t0) / span;
        int lerp(int shift) {
          final a = (c0 >> shift) & 0xFF, b = (c1 >> shift) & 0xFF;
          return (a + (b - a) * f).round().clamp(0, 255);
        }

        return lerp(24) << 24 | lerp(16) << 16 | lerp(8) << 8 | lerp(0);
      }
    }
    return k.last.$2;
  }

  /// Whether it is opaque white everywhere.
  bool get isWhite => keys.every((k) => k.$2 == 0xFFFFFFFF);

  /// A copy through [keys] when given, put in time order.
  ParticleGradient copyWith({List<(double, int)>? keys}) => ParticleGradient(
    keys == null
        ? this.keys
        : ([...keys]..sort((a, b) => a.$1.compareTo(b.$1))),
  );

  /// As saved.
  List<List<Object>> toJson() => [
    for (final (t, c) in keys) [t, _hex(c)],
  ];

  /// [json] read as a gradient: a colour (held all the way), or
  /// `[[t, colour], …]`; [fallback] when absent. A colour is `"#AARRGGBB"`,
  /// `"#RRGGBB"` (opaque) or a 32-bit number.
  static ParticleGradient read(Object? json, ParticleGradient fallback) {
    if (json == null) return fallback;
    if (json is String || json is num) {
      return ParticleGradient([(0, _colour(json))]);
    }
    final keys = [
      for (final k in json as List)
        ((((k as List)[0] as num).toDouble()).clamp(0.0, 1.0), _colour(k[1])),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return ParticleGradient(keys);
  }

  static String _hex(int c) =>
      '#${(c & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0').toUpperCase()}';

  static int _colour(Object? json) {
    if (json is num) return json.toInt() & 0xFFFFFFFF;
    if (json is String) {
      final s = json.startsWith('#') ? json.substring(1) : json;
      final v = int.tryParse(s, radix: 16);
      if (v != null && s.length == 6) return 0xFF000000 | v;
      if (v != null && s.length == 8) return v;
    }
    throw FormatException('"$json" is not a colour (#AARRGGBB or #RRGGBB).');
  }

  @override
  bool operator ==(Object other) =>
      other is ParticleGradient &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Where an emitter's particles start, in the effect's own space (engine
/// axes: +Z is the effect's forward, the way a cone points).
enum ParticleShapeKind {
  /// At the effect's origin, heading forward.
  point,

  /// In a ball of [ParticleShapeSpec.radius], heading out.
  sphere,

  /// In the forward half of a ball, heading out.
  hemisphere,

  /// On a disc of [ParticleShapeSpec.radius] facing forward, heading out
  /// within [ParticleShapeSpec.angle] of forward: a muzzle's blast, a
  /// fountain.
  cone,

  /// In a box of [ParticleShapeSpec.size], heading forward.
  box,

  /// On a ring of [ParticleShapeSpec.radius] across forward, heading out
  /// from its centre: a shockwave.
  circle,

  /// Along a line of [ParticleShapeSpec.length] across the effect (its x
  /// axis), heading forward.
  edge,
}

/// Where particles live once born.
enum ParticleSpace {
  /// In the world: they stay where they were let go as the effect moves on
  /// — smoke, sparks.
  world,

  /// In the effect's own space: they move with it — a flame on a torch, a
  /// muzzle's flash.
  local,
}

/// Which way a particle's quad faces.
enum ParticleFacing {
  /// At the camera.
  billboard,

  /// At the camera, stretched along the way it moves: sparks, tracers,
  /// rain.
  stretched,

  /// Flat across the effect's forward (+Z): a flash on the wall a shot
  /// hit, a ring on the ground.
  flat,
}

/// How a particle's colour meets what is behind it.
enum ParticleBlend {
  /// Added: light — fire, sparks, flashes. Never darkens, needs no
  /// sorting.
  additive,

  /// Laid over by its alpha: smoke, dust.
  alpha,
}

/// What particles bounce off.
enum ParticleCollisionMode {
  /// Nothing.
  none,

  /// The plane through the effect's origin facing its forward: the wall or
  /// floor an effect was played on (a hit's sparks).
  surface,

  /// The ground under the effect where it starts, found once.
  ground,

  /// Anything in the world with a 3-D physics body: rays cast through
  /// physics, a few each step shared by every such particle in turn, so
  /// the cost stays bounded however many there are. World-space emitters
  /// only.
  world,
}

/// When a sub-emitter fires.
enum ParticleSubEmitterTrigger {
  /// As each particle is born.
  birth,

  /// As each particle dies.
  death,

  /// As a particle bounces.
  collision,
}

/// How a texture sheet's frames are played.
enum ParticleSheetMode {
  /// Once (or [ParticleSheetSpec.cycles] times) over each particle's life.
  overLifetime,

  /// At [ParticleSheetSpec.fps], looping.
  fps,

  /// One frame each, chosen at random.
  random,
}

/// A quality an emitter needs before it is shown.
enum ParticleQualityLevel {
  /// Always shown.
  low,

  /// Shown at medium and high.
  medium,

  /// Shown at high only: the extras.
  high,
}

/// Where an emitter's particles start, and which way they head.
final class ParticleShapeSpec {
  /// A shape; a point by default.
  const ParticleShapeSpec({
    this.kind = ParticleShapeKind.point,
    this.radius = 0.5,
    this.thickness = 1,
    this.angle = 25,
    this.arc = 360,
    this.size = (1, 1, 1),
    this.length = 1,
    this.offset = (0, 0, 0),
    this.rotation = (0, 0, 0),
    this.randomDirection = 0,
  });

  /// Which shape.
  final ParticleShapeKind kind;

  /// A sphere's, cone's or circle's radius, metres.
  final double radius;

  /// How far in from the outside particles start, as a share of [radius]:
  /// 0 on the surface only, 1 anywhere inside.
  final double thickness;

  /// A cone's spread from forward, degrees.
  final double angle;

  /// How much of a circle, cone or sphere is used, degrees round forward.
  final double arc;

  /// A box's size, metres.
  final (double, double, double) size;

  /// An edge's length, metres.
  final double length;

  /// Where the shape sits in the effect, metres.
  final (double, double, double) offset;

  /// How the shape is turned in the effect, degrees about x, y then z.
  final (double, double, double) rotation;

  /// How far each heading is pulled toward a random one: 0 none, 1 any
  /// way at all.
  final double randomDirection;

  static const ParticleShapeSpec _defaults = ParticleShapeSpec();

  /// A copy with the given values replaced.
  ParticleShapeSpec copyWith({
    ParticleShapeKind? kind,
    double? radius,
    double? thickness,
    double? angle,
    double? arc,
    (double, double, double)? size,
    double? length,
    (double, double, double)? offset,
    (double, double, double)? rotation,
    double? randomDirection,
  }) => ParticleShapeSpec(
    kind: kind ?? this.kind,
    radius: radius ?? this.radius,
    thickness: thickness ?? this.thickness,
    angle: angle ?? this.angle,
    arc: arc ?? this.arc,
    size: size ?? this.size,
    length: length ?? this.length,
    offset: offset ?? this.offset,
    rotation: rotation ?? this.rotation,
    randomDirection: randomDirection ?? this.randomDirection,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    List<double> v((double, double, double) t) => [t.$1, t.$2, t.$3];
    final d = _defaults;
    return {
      if (kind != d.kind) 'kind': kind.name,
      if (radius != d.radius) 'radius': radius,
      if (thickness != d.thickness) 'thickness': thickness,
      if (angle != d.angle) 'angle': angle,
      if (arc != d.arc) 'arc': arc,
      if (size != d.size) 'size': v(size),
      if (length != d.length) 'length': length,
      if (offset != d.offset) 'offset': v(offset),
      if (rotation != d.rotation) 'rotation': v(rotation),
      if (randomDirection != d.randomDirection)
        'randomDirection': randomDirection,
    };
  }

  /// Reads a saved shape.
  static ParticleShapeSpec read(Object? json) {
    if (json == null) return _defaults;
    final m = json as Map;
    final d = _defaults;
    return ParticleShapeSpec(
      kind: _named(ParticleShapeKind.values, m['kind'], d.kind),
      radius: _number(m['radius'], d.radius),
      thickness: _number(m['thickness'], d.thickness).clamp(0.0, 1.0),
      angle: _number(m['angle'], d.angle),
      arc: _number(m['arc'], d.arc),
      size: _vector(m['size'], d.size),
      length: _number(m['length'], d.length),
      offset: _vector(m['offset'], d.offset),
      rotation: _vector(m['rotation'], d.rotation),
      randomDirection: _number(
        m['randomDirection'],
        d.randomDirection,
      ).clamp(0.0, 1.0),
    );
  }
}

/// A number of particles let out at once.
final class ParticleBurst {
  /// [count] particles at [time] seconds into each cycle; [cycles] times
  /// (0: every [interval] until the cycle ends), each with [probability].
  const ParticleBurst({
    this.time = 0,
    this.count = const ParticleRange(10),
    this.cycles = 1,
    this.interval = 0.1,
    this.probability = 1,
  });

  /// Seconds into the emitter's cycle.
  final double time;

  /// How many.
  final ParticleRange count;

  /// How many times (0: until the cycle ends).
  final int cycles;

  /// Seconds between repeats.
  final double interval;

  /// The chance each repeat happens, 0–1.
  final double probability;

  static const ParticleBurst _defaults = ParticleBurst();

  /// A copy with the given values replaced.
  ParticleBurst copyWith({
    double? time,
    ParticleRange? count,
    int? cycles,
    double? interval,
    double? probability,
  }) => ParticleBurst(
    time: time ?? this.time,
    count: count ?? this.count,
    cycles: cycles ?? this.cycles,
    interval: interval ?? this.interval,
    probability: probability ?? this.probability,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    return {
      if (time != d.time) 'time': time,
      if (count != d.count) 'count': count.toJson(),
      if (cycles != d.cycles) 'cycles': cycles,
      if (interval != d.interval) 'interval': interval,
      if (probability != d.probability) 'probability': probability,
    };
  }

  /// Reads a saved burst.
  static ParticleBurst read(Object? json) {
    final m = json as Map;
    final d = _defaults;
    return ParticleBurst(
      time: _number(m['time'], d.time),
      count: ParticleRange.read(m['count'], d.count),
      cycles: finiteInt(m['cycles'] as num?) ?? d.cycles,
      interval: _number(m['interval'], d.interval),
      probability: _number(m['probability'], d.probability).clamp(0.0, 1.0),
    );
  }
}

/// Turbulence: particles pushed about by smooth noise.
final class ParticleNoiseSpec {
  /// Noise of [strength] m/s² at [frequency] per metre, drifting at
  /// [scroll] per second.
  const ParticleNoiseSpec({
    this.strength = 0,
    this.frequency = 1,
    this.scroll = 0,
  });

  /// How hard it pushes, m/s²; 0 for none.
  final double strength;

  /// How fine it is: changes per metre.
  final double frequency;

  /// How fast it changes where it is, per second.
  final double scroll;

  static const ParticleNoiseSpec _defaults = ParticleNoiseSpec();

  /// A copy with the given values replaced.
  ParticleNoiseSpec copyWith({
    double? strength,
    double? frequency,
    double? scroll,
  }) => ParticleNoiseSpec(
    strength: strength ?? this.strength,
    frequency: frequency ?? this.frequency,
    scroll: scroll ?? this.scroll,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    return {
      if (strength != d.strength) 'strength': strength,
      if (frequency != d.frequency) 'frequency': frequency,
      if (scroll != d.scroll) 'scroll': scroll,
    };
  }

  /// Reads saved noise.
  static ParticleNoiseSpec read(Object? json) {
    if (json == null) return _defaults;
    final m = json as Map;
    final d = _defaults;
    return ParticleNoiseSpec(
      strength: _number(m['strength'], d.strength),
      frequency: _number(m['frequency'], d.frequency),
      scroll: _number(m['scroll'], d.scroll),
    );
  }
}

/// What particles bounce off, and how.
final class ParticleCollisionSpec {
  /// Bouncing off [mode]'s plane, keeping [bounce] of the speed into it
  /// and [1 - friction] of the speed along it, losing [lifeLoss] of their
  /// life each bounce.
  const ParticleCollisionSpec({
    this.mode = ParticleCollisionMode.none,
    this.bounce = 0.3,
    this.friction = 0.2,
    this.lifeLoss = 0,
    this.layers = 0xFFFF,
  });

  /// What they bounce off.
  final ParticleCollisionMode mode;

  /// The share of speed into the plane kept, turned round.
  final double bounce;

  /// The share of speed along the plane lost.
  final double friction;

  /// The share of a particle's whole life lost each bounce: 1 ends it
  /// where it hits (a tracer meeting a wall).
  final double lifeLoss;

  /// [ParticleCollisionMode.world]: the physics layers hit, one bit each
  /// (all by default).
  final int layers;

  static const ParticleCollisionSpec _defaults = ParticleCollisionSpec();

  /// A copy with the given values replaced.
  ParticleCollisionSpec copyWith({
    ParticleCollisionMode? mode,
    double? bounce,
    double? friction,
    double? lifeLoss,
    int? layers,
  }) => ParticleCollisionSpec(
    mode: mode ?? this.mode,
    bounce: bounce ?? this.bounce,
    friction: friction ?? this.friction,
    lifeLoss: lifeLoss ?? this.lifeLoss,
    layers: layers ?? this.layers,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    return {
      if (mode != d.mode) 'mode': mode.name,
      if (bounce != d.bounce) 'bounce': bounce,
      if (friction != d.friction) 'friction': friction,
      if (lifeLoss != d.lifeLoss) 'lifeLoss': lifeLoss,
      if (layers != d.layers) 'layers': layers,
    };
  }

  /// Reads a saved collision.
  static ParticleCollisionSpec read(Object? json) {
    if (json == null) return _defaults;
    final m = json as Map;
    final d = _defaults;
    return ParticleCollisionSpec(
      mode: _named(ParticleCollisionMode.values, m['mode'], d.mode),
      bounce: _number(m['bounce'], d.bounce).clamp(0.0, 1.0),
      friction: _number(m['friction'], d.friction).clamp(0.0, 1.0),
      lifeLoss: _number(m['lifeLoss'], d.lifeLoss).clamp(0.0, 1.0),
      layers: (finiteInt(m['layers'] as num?) ?? d.layers) & 0xFFFF,
    );
  }
}

/// A strip each particle leaves behind it: a tracer's streak, a sword's
/// swipe, a rocket's smoke. Its points are where the particle was, each
/// kept [lifetime] seconds (on after the particle has gone, so a trail
/// fades out rather than vanishing), facing the camera, [width] wide and
/// coloured [color] along its length.
final class ParticleTrailSpec {
  /// A trail; every value has a default.
  const ParticleTrailSpec({
    this.lifetime = 0.3,
    this.minDistance = 0.05,
    this.maxPoints = 16,
    this.width = ParticleCurve.fadeOut,
    this.color = const ParticleGradient([(0.0, 0xFFFFFFFF), (1.0, 0x00FFFFFF)]),
    this.sprite = 'softDot',
    this.texture = '',
    this.drawParticle = true,
  });

  /// How long each point stays, seconds: how long the trail is, in time.
  final double lifetime;

  /// How far a particle moves before its trail takes a new point, metres.
  final double minDistance;

  /// The most points a trail keeps (2–64): with [minDistance] and
  /// [lifetime], how smooth its bends are.
  final int maxPoints;

  /// Its width along its length (0 at the particle, 1 at the end), as a
  /// share of the particle's size.
  final ParticleCurve width;

  /// Its colour along its length (0 at the particle, 1 at the end), times
  /// the particle's colour.
  final ParticleGradient color;

  /// A built-in sprite whose middle row is laid across the strip; not used
  /// when [texture] is set.
  final String sprite;

  /// A project image stretched over the strip (across is u, along v);
  /// empty for none.
  final String texture;

  /// Whether the particle itself is drawn too, or only its trail.
  final bool drawParticle;

  static const ParticleTrailSpec _defaults = ParticleTrailSpec();

  /// [maxPoints] kept within what a trail holds.
  int get points => maxPoints.clamp(2, 64);

  /// A copy with the given values replaced.
  ParticleTrailSpec copyWith({
    double? lifetime,
    double? minDistance,
    int? maxPoints,
    ParticleCurve? width,
    ParticleGradient? color,
    String? sprite,
    String? texture,
    bool? drawParticle,
  }) => ParticleTrailSpec(
    lifetime: lifetime ?? this.lifetime,
    minDistance: minDistance ?? this.minDistance,
    maxPoints: maxPoints ?? this.maxPoints,
    width: width ?? this.width,
    color: color ?? this.color,
    sprite: sprite ?? this.sprite,
    texture: texture ?? this.texture,
    drawParticle: drawParticle ?? this.drawParticle,
  );

  /// As saved: what differs from the defaults (an empty map is a trail
  /// with every default).
  Map<String, Object> toJson() {
    final d = _defaults;
    return {
      if (lifetime != d.lifetime) 'lifetime': lifetime,
      if (minDistance != d.minDistance) 'minDistance': minDistance,
      if (maxPoints != d.maxPoints) 'maxPoints': maxPoints,
      if (width != d.width) 'width': width.toJson(),
      if (color != d.color) 'color': color.toJson(),
      if (sprite != d.sprite) 'sprite': sprite,
      if (texture.isNotEmpty) 'texture': texture,
      if (!drawParticle) 'drawParticle': false,
    };
  }

  /// Reads a saved trail.
  static ParticleTrailSpec read(Object? json) {
    final m = json as Map;
    final d = _defaults;
    return ParticleTrailSpec(
      lifetime: math.max(0.0, _number(m['lifetime'], d.lifetime)),
      minDistance: math.max(0.0, _number(m['minDistance'], d.minDistance)),
      maxPoints: (finiteInt(m['maxPoints'] as num?) ?? d.maxPoints).clamp(
        2,
        64,
      ),
      width: ParticleCurve.read(m['width'], d.width),
      color: ParticleGradient.read(m['color'], d.color),
      sprite: m['sprite'] as String? ?? d.sprite,
      texture: m['texture'] as String? ?? '',
      drawParticle: m['drawParticle'] as bool? ?? true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ParticleTrailSpec &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Particles drawn as small lit meshes rather than quads: debris, shell
/// casings, pebbles. Each is turned by its rotation and spin about an
/// axis of its own, and is as large across as the particle's size.
///
/// A mesh of a model file ([model]) is drawn in that model's material; a
/// built-in mesh ([model] empty) in one made from [color], [metallic] and
/// [roughness]. Every particle on one mesh is one draw call, whatever the
/// number of effects; their colour and alpha over life don't apply (shrink
/// them with `sizeOverLife` instead).
final class ParticleMeshSpec {
  /// A mesh; a built-in chunk by default.
  const ParticleMeshSpec({
    this.model = '',
    this.mesh = 'chunk',
    this.color = 0xFF8A8580,
    this.metallic = 0,
    this.roughness = 0.8,
    this.castShadows = false,
    this.axis = (0, 0, 0),
  });

  /// A model file (`.glb`, `.gltf`) whose [mesh] is drawn; empty for a
  /// built-in mesh.
  final String model;

  /// The mesh: one of [model]'s by name (its first when empty or not
  /// found), or a built-in one (`cube`, `chunk`, `shard`, `casing`,
  /// `ball`).
  final String mesh;

  /// A built-in mesh's colour: ARGB, sRGB.
  final int color;

  /// A built-in mesh's metalness, 0–1.
  final double metallic;

  /// A built-in mesh's roughness, 0–1.
  final double roughness;

  /// Whether they cast shadows (each mesh a shadow draw more).
  final bool castShadows;

  /// The axis they turn about, in the effect's space; (0, 0, 0) for one at
  /// random each.
  final (double, double, double) axis;

  /// Whether it is one of the engine's own meshes.
  bool get isBuiltIn => model.isEmpty;

  static const ParticleMeshSpec _defaults = ParticleMeshSpec();

  /// A copy with the given values replaced.
  ParticleMeshSpec copyWith({
    String? model,
    String? mesh,
    int? color,
    double? metallic,
    double? roughness,
    bool? castShadows,
    (double, double, double)? axis,
  }) => ParticleMeshSpec(
    model: model ?? this.model,
    mesh: mesh ?? this.mesh,
    color: color ?? this.color,
    metallic: metallic ?? this.metallic,
    roughness: roughness ?? this.roughness,
    castShadows: castShadows ?? this.castShadows,
    axis: axis ?? this.axis,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    return {
      if (model.isNotEmpty) 'model': model,
      if (mesh != d.mesh) 'mesh': mesh,
      if (color != d.color) 'color': ParticleGradient._hex(color),
      if (metallic != d.metallic) 'metallic': metallic,
      if (roughness != d.roughness) 'roughness': roughness,
      if (castShadows) 'castShadows': true,
      if (axis != d.axis) 'axis': [axis.$1, axis.$2, axis.$3],
    };
  }

  /// Reads a saved mesh.
  static ParticleMeshSpec read(Object? json) {
    final m = json as Map;
    final d = _defaults;
    return ParticleMeshSpec(
      model: m['model'] as String? ?? '',
      mesh: m['mesh'] as String? ?? d.mesh,
      color: m['color'] == null
          ? d.color
          : ParticleGradient._colour(m['color']),
      metallic: _number(m['metallic'], d.metallic).clamp(0.0, 1.0),
      roughness: _number(m['roughness'], d.roughness).clamp(0.0, 1.0),
      castShadows: m['castShadows'] as bool? ?? false,
      axis: _vector(m['axis'], d.axis),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ParticleMeshSpec &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Another emitter of the same effect fired by this one's particles.
final class ParticleSubEmitterSpec {
  /// [emitter] fired on [trigger], [count] particles each time, with
  /// [probability].
  const ParticleSubEmitterSpec({
    required this.emitter,
    this.trigger = ParticleSubEmitterTrigger.death,
    this.count = const ParticleRange(1),
    this.probability = 1,
    this.inheritColor = false,
    this.inheritVelocity = 0,
  });

  /// The emitter fired, by name: one marked
  /// [ParticleEmitterSpec.triggeredOnly].
  final String emitter;

  /// When.
  final ParticleSubEmitterTrigger trigger;

  /// How many particles each time.
  final ParticleRange count;

  /// The chance it fires, 0–1.
  final double probability;

  /// Whether its particles take the colour of the one that fired them.
  final bool inheritColor;

  /// The share of the firing particle's velocity its particles start with.
  final double inheritVelocity;

  /// A copy with the given values replaced.
  ParticleSubEmitterSpec copyWith({
    String? emitter,
    ParticleSubEmitterTrigger? trigger,
    ParticleRange? count,
    double? probability,
    bool? inheritColor,
    double? inheritVelocity,
  }) => ParticleSubEmitterSpec(
    emitter: emitter ?? this.emitter,
    trigger: trigger ?? this.trigger,
    count: count ?? this.count,
    probability: probability ?? this.probability,
    inheritColor: inheritColor ?? this.inheritColor,
    inheritVelocity: inheritVelocity ?? this.inheritVelocity,
  );

  /// As saved.
  Map<String, Object> toJson() => {
    'emitter': emitter,
    if (trigger != ParticleSubEmitterTrigger.death) 'trigger': trigger.name,
    if (count != const ParticleRange(1)) 'count': count.toJson(),
    if (probability != 1) 'probability': probability,
    if (inheritColor) 'inheritColor': true,
    if (inheritVelocity != 0) 'inheritVelocity': inheritVelocity,
  };

  /// Reads a saved sub-emitter.
  static ParticleSubEmitterSpec read(Object? json) {
    final m = json as Map;
    return ParticleSubEmitterSpec(
      emitter: m['emitter'] as String? ?? '',
      trigger: _named(
        ParticleSubEmitterTrigger.values,
        m['trigger'],
        ParticleSubEmitterTrigger.death,
      ),
      count: ParticleRange.read(m['count'], const ParticleRange(1)),
      probability: _number(m['probability'], 1).clamp(0.0, 1.0),
      inheritColor: m['inheritColor'] as bool? ?? false,
      inheritVelocity: _number(m['inheritVelocity'], 0),
    );
  }
}

/// A texture cut into frames played on each particle (a flipbook).
final class ParticleSheetSpec {
  /// [columns] × [rows] frames, [frames] of them used (0: all), played by
  /// [mode].
  const ParticleSheetSpec({
    this.columns = 1,
    this.rows = 1,
    this.frames = 0,
    this.mode = ParticleSheetMode.overLifetime,
    this.fps = 12,
    this.cycles = 1,
    this.randomStart = false,
  });

  /// Frames across.
  final int columns;

  /// Frames down.
  final int rows;

  /// Frames used, row by row from the top left; 0 for all.
  final int frames;

  /// How they are played.
  final ParticleSheetMode mode;

  /// Frames a second, for [ParticleSheetMode.fps].
  final double fps;

  /// Times through the frames over a life, for
  /// [ParticleSheetMode.overLifetime].
  final double cycles;

  /// Whether each particle starts on a random frame.
  final bool randomStart;

  /// Frames used.
  int get frameCount {
    final all = columns * rows;
    return frames <= 0 || frames > all ? all : frames;
  }

  /// Whether it is one frame: no sheet.
  bool get isSingle => columns * rows <= 1;

  static const ParticleSheetSpec _defaults = ParticleSheetSpec();

  /// A copy with the given values replaced.
  ParticleSheetSpec copyWith({
    int? columns,
    int? rows,
    int? frames,
    ParticleSheetMode? mode,
    double? fps,
    double? cycles,
    bool? randomStart,
  }) => ParticleSheetSpec(
    columns: columns ?? this.columns,
    rows: rows ?? this.rows,
    frames: frames ?? this.frames,
    mode: mode ?? this.mode,
    fps: fps ?? this.fps,
    cycles: cycles ?? this.cycles,
    randomStart: randomStart ?? this.randomStart,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    return {
      if (columns != d.columns) 'columns': columns,
      if (rows != d.rows) 'rows': rows,
      if (frames != d.frames) 'frames': frames,
      if (mode != d.mode) 'mode': mode.name,
      if (fps != d.fps) 'fps': fps,
      if (cycles != d.cycles) 'cycles': cycles,
      if (randomStart) 'randomStart': true,
    };
  }

  /// Reads a saved sheet.
  static ParticleSheetSpec read(Object? json) {
    if (json == null) return _defaults;
    final m = json as Map;
    final d = _defaults;
    return ParticleSheetSpec(
      columns: (finiteInt(m['columns'] as num?) ?? d.columns).clamp(1, 64),
      rows: (finiteInt(m['rows'] as num?) ?? d.rows).clamp(1, 64),
      frames: finiteInt(m['frames'] as num?) ?? d.frames,
      mode: _named(ParticleSheetMode.values, m['mode'], d.mode),
      fps: _number(m['fps'], d.fps),
      cycles: _number(m['cycles'], d.cycles),
      randomStart: m['randomStart'] as bool? ?? false,
    );
  }
}

/// How an emitter's particles are drawn.
final class ParticleRenderSpec {
  /// Drawn with [sprite] (or [texture]), facing by [facing], blended by
  /// [blend].
  const ParticleRenderSpec({
    this.sprite = 'softDot',
    this.texture = '',
    this.sheet = const ParticleSheetSpec(),
    this.facing = ParticleFacing.billboard,
    this.blend = ParticleBlend.additive,
    this.speedScale = 0.02,
    this.lengthScale = 1,
    this.softness = 0,
    this.mesh,
  });

  /// A built-in sprite the engine makes (`softDot`, `spark`, `star`,
  /// `smoke`, …); not used when [texture] is set.
  final String sprite;

  /// A project image drawn instead of [sprite], cut by [sheet]; empty for
  /// none.
  final String texture;

  /// [texture]'s frames.
  final ParticleSheetSpec sheet;

  /// Which way the quads face.
  final ParticleFacing facing;

  /// How they blend.
  final ParticleBlend blend;

  /// [ParticleFacing.stretched]: how long the tail is for the speed —
  /// seconds of travel behind the particle.
  final double speedScale;

  /// [ParticleFacing.stretched]: the length besides the tail, times the
  /// particle's size.
  final double lengthScale;

  /// How far, metres, a quad fades out before it meets what is behind it
  /// (soft particles: smoke on the ground, a glow through a wall's edge);
  /// 0 for a hard edge. Shown at high quality only, where the renderer
  /// draws the scene's depth once more for it.
  final double softness;

  /// The mesh each particle is drawn as instead of a quad; null for quads.
  final ParticleMeshSpec? mesh;

  static const ParticleRenderSpec _defaults = ParticleRenderSpec();

  /// A copy with the given values replaced; quads again with [clearMesh].
  ParticleRenderSpec copyWith({
    String? sprite,
    String? texture,
    ParticleSheetSpec? sheet,
    ParticleFacing? facing,
    ParticleBlend? blend,
    double? speedScale,
    double? lengthScale,
    double? softness,
    ParticleMeshSpec? mesh,
    bool clearMesh = false,
  }) => ParticleRenderSpec(
    sprite: sprite ?? this.sprite,
    texture: texture ?? this.texture,
    sheet: sheet ?? this.sheet,
    facing: facing ?? this.facing,
    blend: blend ?? this.blend,
    speedScale: speedScale ?? this.speedScale,
    lengthScale: lengthScale ?? this.lengthScale,
    softness: softness ?? this.softness,
    mesh: clearMesh ? null : mesh ?? this.mesh,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    final sheet = this.sheet.toJson();
    final mesh = this.mesh;
    return {
      if (sprite != d.sprite) 'sprite': sprite,
      if (texture.isNotEmpty) 'texture': texture,
      if (sheet.isNotEmpty) 'sheet': sheet,
      if (facing != d.facing) 'facing': facing.name,
      if (blend != d.blend) 'blend': blend.name,
      if (speedScale != d.speedScale) 'speedScale': speedScale,
      if (lengthScale != d.lengthScale) 'lengthScale': lengthScale,
      if (softness != d.softness) 'softness': softness,
      if (mesh != null) 'mesh': mesh.toJson(),
    };
  }

  /// Reads a saved look.
  static ParticleRenderSpec read(Object? json) {
    if (json == null) return _defaults;
    final m = json as Map;
    final d = _defaults;
    return ParticleRenderSpec(
      sprite: m['sprite'] as String? ?? d.sprite,
      texture: m['texture'] as String? ?? '',
      sheet: ParticleSheetSpec.read(m['sheet']),
      facing: _named(ParticleFacing.values, m['facing'], d.facing),
      blend: _named(ParticleBlend.values, m['blend'], d.blend),
      speedScale: _number(m['speedScale'], d.speedScale),
      lengthScale: _number(m['lengthScale'], d.lengthScale),
      softness: math.max(0.0, _number(m['softness'], d.softness)),
      mesh: m['mesh'] == null ? null : ParticleMeshSpec.read(m['mesh']),
    );
  }
}

/// A light an effect gives off while it plays: a muzzle's flash lighting
/// the walls, an explosion's glow.
final class ParticleLightSpec {
  /// A light of [color] at [intensity] reaching [range] metres, for
  /// [duration] seconds, its intensity times [curve] over that time.
  const ParticleLightSpec({
    this.color = 0xFFFFD08A,
    this.intensity = 10,
    this.range = 4,
    this.duration = 0.1,
    this.curve = ParticleCurve.fadeOut,
    this.offset = (0, 0, 0),
  });

  /// ARGB, sRGB.
  final int color;

  /// How bright.
  final double intensity;

  /// How far it reaches, metres.
  final double range;

  /// How long it shines, seconds.
  final double duration;

  /// Its intensity over [duration] (0–1).
  final ParticleCurve curve;

  /// Where it is in the effect, metres.
  final (double, double, double) offset;

  static const ParticleLightSpec _defaults = ParticleLightSpec();

  /// A copy with the given values replaced.
  ParticleLightSpec copyWith({
    int? color,
    double? intensity,
    double? range,
    double? duration,
    ParticleCurve? curve,
    (double, double, double)? offset,
  }) => ParticleLightSpec(
    color: color ?? this.color,
    intensity: intensity ?? this.intensity,
    range: range ?? this.range,
    duration: duration ?? this.duration,
    curve: curve ?? this.curve,
    offset: offset ?? this.offset,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    return {
      if (color != d.color) 'color': ParticleGradient._hex(color),
      if (intensity != d.intensity) 'intensity': intensity,
      if (range != d.range) 'range': range,
      if (duration != d.duration) 'duration': duration,
      if (curve != d.curve) 'curve': curve.toJson(),
      if (offset != d.offset) 'offset': [offset.$1, offset.$2, offset.$3],
    };
  }

  /// Reads a saved light.
  static ParticleLightSpec read(Object? json) {
    final m = json as Map;
    final d = _defaults;
    return ParticleLightSpec(
      color: m['color'] == null
          ? d.color
          : ParticleGradient._colour(m['color']),
      intensity: _number(m['intensity'], d.intensity),
      range: _number(m['range'], d.range),
      duration: _number(m['duration'], d.duration),
      curve: ParticleCurve.read(m['curve'], d.curve),
      offset: _vector(m['offset'], d.offset),
    );
  }
}

/// One emitter of a [ParticleEffectFile]: where its particles start, how
/// many, how they move and change over their lives, and how they look.
///
/// Distances are metres and times seconds, in the engine's axes (+Y down:
/// gravity pulls toward +Y). Angles are degrees.
final class ParticleEmitterSpec {
  /// An emitter; every value has a default.
  const ParticleEmitterSpec({
    this.name = 'Emitter',
    this.enabled = true,
    this.duration = 1,
    this.loop = false,
    this.prewarm = false,
    this.delay = const ParticleRange(0),
    this.maxParticles = 100,
    this.space = ParticleSpace.world,
    this.rate = const ParticleRange(0),
    this.rateOverDistance = 0,
    this.bursts = const [],
    this.shape = const ParticleShapeSpec(),
    this.lifetime = const ParticleRange(1),
    this.speed = const ParticleRange(1),
    this.size = const ParticleRange(0.1),
    this.aspect = const ParticleRange(1),
    this.rotation = const ParticleRange(0),
    this.spin = const ParticleRange(0),
    this.color = ParticleGradient.white,
    this.intensity = const ParticleRange(1),
    this.colorOverLife = ParticleGradient.white,
    this.sizeOverLife = ParticleCurve.one,
    this.speedOverLife = ParticleCurve.one,
    this.gravity = const ParticleRange(0),
    this.drag = 0,
    this.force = (0, 0, 0),
    this.inheritVelocity = 0,
    this.noise = const ParticleNoiseSpec(),
    this.collision = const ParticleCollisionSpec(),
    this.subEmitters = const [],
    this.triggeredOnly = false,
    this.render = const ParticleRenderSpec(),
    this.trail,
    this.minQuality = ParticleQualityLevel.low,
  });

  /// What it is called in its effect (sub-emitters find it by it).
  final String name;

  /// Whether it plays.
  final bool enabled;

  /// One cycle, seconds: how long it emits.
  final double duration;

  /// Whether it starts another cycle when one ends.
  final bool loop;

  /// Whether a looping emitter starts as if it had run a whole cycle.
  final bool prewarm;

  /// Seconds before it starts.
  final ParticleRange delay;

  /// The most particles alive at once.
  final int maxParticles;

  /// Where its particles live.
  final ParticleSpace space;

  /// Particles a second while it emits.
  final ParticleRange rate;

  /// Particles a metre the effect moves: a trail of smoke.
  final double rateOverDistance;

  /// Particles let out at once.
  final List<ParticleBurst> bursts;

  /// Where they start.
  final ParticleShapeSpec shape;

  /// How long each lives, seconds.
  final ParticleRange lifetime;

  /// How fast each starts, m/s, the way the shape heads it.
  final ParticleRange speed;

  /// How big each starts, metres across.
  final ParticleRange size;

  /// Height over width.
  final ParticleRange aspect;

  /// Its turn at birth, degrees (0..360 for any).
  final ParticleRange rotation;

  /// How fast it turns, degrees a second.
  final ParticleRange spin;

  /// Its colour at birth: a point chosen at random along this.
  final ParticleGradient color;

  /// How bright: above 1 glows (bloom).
  final ParticleRange intensity;

  /// Its colour (and alpha) over its life, times its colour at birth.
  final ParticleGradient colorOverLife;

  /// Its size over its life, times its size at birth.
  final ParticleCurve sizeOverLife;

  /// Its speed over its life, as a share: 0 stops it.
  final ParticleCurve speedOverLife;

  /// How much gravity pulls it: 1 is 9.81 m/s² down.
  final ParticleRange gravity;

  /// How quickly it slows, per second.
  final double drag;

  /// A steady push, m/s², in the world: wind.
  final (double, double, double) force;

  /// The share of the effect's own velocity each starts with.
  final double inheritVelocity;

  /// Turbulence.
  final ParticleNoiseSpec noise;

  /// What it bounces off.
  final ParticleCollisionSpec collision;

  /// Other emitters its particles fire.
  final List<ParticleSubEmitterSpec> subEmitters;

  /// Whether it emits only when another emitter's particles fire it.
  final bool triggeredOnly;

  /// How it is drawn.
  final ParticleRenderSpec render;

  /// The strip each particle leaves behind it; null for none.
  final ParticleTrailSpec? trail;

  /// The lowest quality it is shown at.
  final ParticleQualityLevel minQuality;

  static const ParticleEmitterSpec _defaults = ParticleEmitterSpec();

  /// A copy with the given values replaced; no trail with [clearTrail].
  ParticleEmitterSpec copyWith({
    String? name,
    bool? enabled,
    double? duration,
    bool? loop,
    bool? prewarm,
    ParticleRange? delay,
    int? maxParticles,
    ParticleSpace? space,
    ParticleRange? rate,
    double? rateOverDistance,
    List<ParticleBurst>? bursts,
    ParticleShapeSpec? shape,
    ParticleRange? lifetime,
    ParticleRange? speed,
    ParticleRange? size,
    ParticleRange? aspect,
    ParticleRange? rotation,
    ParticleRange? spin,
    ParticleGradient? color,
    ParticleRange? intensity,
    ParticleGradient? colorOverLife,
    ParticleCurve? sizeOverLife,
    ParticleCurve? speedOverLife,
    ParticleRange? gravity,
    double? drag,
    (double, double, double)? force,
    double? inheritVelocity,
    ParticleNoiseSpec? noise,
    ParticleCollisionSpec? collision,
    List<ParticleSubEmitterSpec>? subEmitters,
    bool? triggeredOnly,
    ParticleRenderSpec? render,
    ParticleTrailSpec? trail,
    bool clearTrail = false,
    ParticleQualityLevel? minQuality,
  }) => ParticleEmitterSpec(
    name: name ?? this.name,
    enabled: enabled ?? this.enabled,
    duration: duration ?? this.duration,
    loop: loop ?? this.loop,
    prewarm: prewarm ?? this.prewarm,
    delay: delay ?? this.delay,
    maxParticles: maxParticles ?? this.maxParticles,
    space: space ?? this.space,
    rate: rate ?? this.rate,
    rateOverDistance: rateOverDistance ?? this.rateOverDistance,
    bursts: bursts ?? this.bursts,
    shape: shape ?? this.shape,
    lifetime: lifetime ?? this.lifetime,
    speed: speed ?? this.speed,
    size: size ?? this.size,
    aspect: aspect ?? this.aspect,
    rotation: rotation ?? this.rotation,
    spin: spin ?? this.spin,
    color: color ?? this.color,
    intensity: intensity ?? this.intensity,
    colorOverLife: colorOverLife ?? this.colorOverLife,
    sizeOverLife: sizeOverLife ?? this.sizeOverLife,
    speedOverLife: speedOverLife ?? this.speedOverLife,
    gravity: gravity ?? this.gravity,
    drag: drag ?? this.drag,
    force: force ?? this.force,
    inheritVelocity: inheritVelocity ?? this.inheritVelocity,
    noise: noise ?? this.noise,
    collision: collision ?? this.collision,
    subEmitters: subEmitters ?? this.subEmitters,
    triggeredOnly: triggeredOnly ?? this.triggeredOnly,
    render: render ?? this.render,
    trail: clearTrail ? null : trail ?? this.trail,
    minQuality: minQuality ?? this.minQuality,
  );

  /// As saved: what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    final shape = this.shape.toJson();
    final noise = this.noise.toJson();
    final collision = this.collision.toJson();
    final render = this.render.toJson();
    return {
      'name': name,
      if (!enabled) 'enabled': false,
      if (duration != d.duration) 'duration': duration,
      if (loop) 'loop': true,
      if (prewarm) 'prewarm': true,
      if (delay != d.delay) 'delay': delay.toJson(),
      if (maxParticles != d.maxParticles) 'maxParticles': maxParticles,
      if (space != d.space) 'space': space.name,
      if (rate != d.rate) 'rate': rate.toJson(),
      if (rateOverDistance != 0) 'rateOverDistance': rateOverDistance,
      if (bursts.isNotEmpty) 'bursts': [for (final b in bursts) b.toJson()],
      if (shape.isNotEmpty) 'shape': shape,
      if (lifetime != d.lifetime) 'lifetime': lifetime.toJson(),
      if (speed != d.speed) 'speed': speed.toJson(),
      if (size != d.size) 'size': size.toJson(),
      if (aspect != d.aspect) 'aspect': aspect.toJson(),
      if (rotation != d.rotation) 'rotation': rotation.toJson(),
      if (spin != d.spin) 'spin': spin.toJson(),
      if (!color.isWhite) 'color': color.toJson(),
      if (intensity != d.intensity) 'intensity': intensity.toJson(),
      if (!colorOverLife.isWhite) 'colorOverLife': colorOverLife.toJson(),
      if (!sizeOverLife.isOne) 'sizeOverLife': sizeOverLife.toJson(),
      if (!speedOverLife.isOne) 'speedOverLife': speedOverLife.toJson(),
      if (gravity != d.gravity) 'gravity': gravity.toJson(),
      if (drag != 0) 'drag': drag,
      if (force != d.force) 'force': [force.$1, force.$2, force.$3],
      if (inheritVelocity != 0) 'inheritVelocity': inheritVelocity,
      if (noise.isNotEmpty) 'noise': noise,
      if (collision.isNotEmpty) 'collision': collision,
      if (subEmitters.isNotEmpty)
        'subEmitters': [for (final s in subEmitters) s.toJson()],
      if (triggeredOnly) 'triggeredOnly': true,
      if (render.isNotEmpty) 'render': render,
      if (trail != null) 'trail': trail!.toJson(),
      if (minQuality != d.minQuality) 'minQuality': minQuality.name,
    };
  }

  /// Reads a saved emitter.
  static ParticleEmitterSpec read(Object? json) {
    final m = json as Map;
    final d = _defaults;
    return ParticleEmitterSpec(
      name: m['name'] as String? ?? d.name,
      enabled: m['enabled'] as bool? ?? true,
      duration: _number(m['duration'], d.duration),
      loop: m['loop'] as bool? ?? false,
      prewarm: m['prewarm'] as bool? ?? false,
      delay: ParticleRange.read(m['delay'], d.delay),
      maxParticles: (finiteInt(m['maxParticles'] as num?) ?? d.maxParticles)
          .clamp(1, 100000),
      space: _named(ParticleSpace.values, m['space'], d.space),
      rate: ParticleRange.read(m['rate'], d.rate),
      rateOverDistance: _number(m['rateOverDistance'], 0),
      bursts: [
        for (final b in (m['bursts'] as List?) ?? const [])
          ParticleBurst.read(b),
      ],
      shape: ParticleShapeSpec.read(m['shape']),
      lifetime: ParticleRange.read(m['lifetime'], d.lifetime),
      speed: ParticleRange.read(m['speed'], d.speed),
      size: ParticleRange.read(m['size'], d.size),
      aspect: ParticleRange.read(m['aspect'], d.aspect),
      rotation: ParticleRange.read(m['rotation'], d.rotation),
      spin: ParticleRange.read(m['spin'], d.spin),
      color: ParticleGradient.read(m['color'], d.color),
      intensity: ParticleRange.read(m['intensity'], d.intensity),
      colorOverLife: ParticleGradient.read(m['colorOverLife'], d.colorOverLife),
      sizeOverLife: ParticleCurve.read(m['sizeOverLife'], d.sizeOverLife),
      speedOverLife: ParticleCurve.read(m['speedOverLife'], d.speedOverLife),
      gravity: ParticleRange.read(m['gravity'], d.gravity),
      drag: _number(m['drag'], 0),
      force: _vector(m['force'], d.force),
      inheritVelocity: _number(m['inheritVelocity'], 0),
      noise: ParticleNoiseSpec.read(m['noise']),
      collision: ParticleCollisionSpec.read(m['collision']),
      subEmitters: [
        for (final s in (m['subEmitters'] as List?) ?? const [])
          ParticleSubEmitterSpec.read(s),
      ],
      triggeredOnly: m['triggeredOnly'] as bool? ?? false,
      render: ParticleRenderSpec.read(m['render']),
      trail: m['trail'] == null ? null : ParticleTrailSpec.read(m['trail']),
      minQuality: _named(
        ParticleQualityLevel.values,
        m['minQuality'],
        d.minQuality,
      ),
    );
  }
}

/// A particle effect saved in its own file (`*.particles.json`): a muzzle's
/// flash, a hit's sparks, a fire — one or more [emitters] played together,
/// and a [light] it may give off. Scenes and game code play it by path.
final class ParticleEffectFile {
  /// An effect of [emitters].
  const ParticleEffectFile({
    this.emitters = const [],
    this.light,
    this.cullDistance = 80,
  });

  /// The newest format this reads and writes.
  static const int formatVersion = 1;

  /// The end of a particle effect's file name.
  static const String ending = '.particles.json';

  /// Whether [path] names a particle effect file.
  static bool isParticleEffectPath(String path) =>
      path.toLowerCase().endsWith(ending);

  /// Its emitters, drawn in this order where they overlap at one distance.
  final List<ParticleEmitterSpec> emitters;

  /// A light it gives off while it plays; null for none.
  final ParticleLightSpec? light;

  /// Metres from the camera beyond which it is neither run nor drawn
  /// (0: always).
  final double cullDistance;

  /// A copy with the given values replaced; no light with [clearLight].
  ParticleEffectFile copyWith({
    List<ParticleEmitterSpec>? emitters,
    ParticleLightSpec? light,
    bool clearLight = false,
    double? cullDistance,
  }) => ParticleEffectFile(
    emitters: emitters ?? this.emitters,
    light: clearLight ? null : light ?? this.light,
    cullDistance: cullDistance ?? this.cullDistance,
  );

  /// The emitter called [name], or null.
  ParticleEmitterSpec? emitterNamed(String name) {
    for (final e in emitters) {
      if (e.name == name) return e;
    }
    return null;
  }

  /// How long it plays before it is done, seconds: the latest any of its
  /// emitters that do not loop lets out a particle (after its delay and
  /// cycle) plus how long that particle lives — for one fired by another's
  /// particles, after the last of those; infinite when one loops.
  double get length {
    var longest = light?.duration ?? 0;
    var fired = 0.0;
    for (final e in emitters) {
      if (!e.enabled) continue;
      if (e.triggeredOnly) {
        if (e.lifetime.max > fired) fired = e.lifetime.max;
        continue;
      }
      if (e.loop) return double.infinity;
      // A trail fades out after its particle has gone.
      final end =
          e.delay.max + e.duration + e.lifetime.max + (e.trail?.lifetime ?? 0);
      if (end > longest) longest = end;
    }
    return longest + fired;
  }

  /// What is wrong with it, for a person: emitters sharing a name,
  /// sub-emitters naming no emitter or one not marked triggered-only, a
  /// loop with no duration, world collision in the effect's own space.
  List<String> validate() {
    final problems = <String>[];
    final names = <String>{};
    for (final e in emitters) {
      if (!names.add(e.name)) {
        problems.add('Two emitters are called "${e.name}".');
      }
    }
    for (final e in emitters) {
      for (final s in e.subEmitters) {
        final target = emitterNamed(s.emitter);
        if (target == null) {
          problems.add(
            '"${e.name}" fires "${s.emitter}", which is not an emitter here.',
          );
        } else if (!target.triggeredOnly) {
          problems.add(
            '"${e.name}" fires "${s.emitter}", which emits by itself too: '
            'mark it triggered only.',
          );
        } else if (identical(target, e)) {
          problems.add('"${e.name}" fires itself.');
        }
      }
      if (e.duration <= 0 && e.loop) {
        problems.add('"${e.name}" loops with no duration.');
      }
      if (e.collision.mode == ParticleCollisionMode.world &&
          e.space == ParticleSpace.local) {
        problems.add(
          '"${e.name}" collides with the world but its particles live in '
          "the effect's own space: world collision needs world space.",
        );
      }
    }
    return problems;
  }

  /// The format version [json] declares (1 when it declares none).
  static int versionOf(Map json) => readFormatVersion(
    json,
    'formatVersion',
    kind: 'particle effect',
    missing: 1,
  );

  /// Reads a saved effect. Throws an [UnsupportedFormatVersionException]
  /// for one newer than this reads, a [FormatException] for one that is
  /// broken.
  factory ParticleEffectFile.fromJson(Map json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        'particle effect',
        version,
        formatVersion,
      );
    }
    return readingJson(
      'Particle effect',
      () => ParticleEffectFile(
        emitters: [
          for (final e in (json['emitters'] as List?) ?? const [])
            ParticleEmitterSpec.read(e),
        ],
        light: json['light'] == null
            ? null
            : ParticleLightSpec.read(json['light']),
        cullDistance: _number(json['cullDistance'], 80),
      ),
    );
  }

  /// Reads [source], an effect file's text.
  factory ParticleEffectFile.parse(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('This particle effect is not JSON: ${e.message}');
    }
    if (json is! Map) {
      throw const FormatException(
        'A particle effect file holds a JSON object.',
      );
    }
    return ParticleEffectFile.fromJson(json);
  }

  /// As saved: the version, then what differs from the defaults.
  Map<String, Object> toJson() => {
    'formatVersion': formatVersion,
    if (cullDistance != 80) 'cullDistance': cullDistance,
    if (light != null) 'light': light!.toJson(),
    'emitters': [for (final e in emitters) e.toJson()],
  };

  /// The file's text: indented JSON with a newline at the end.
  String encode() =>
      '${const JsonEncoder.withIndent('  ').convert(toJson())}\n';

  @override
  bool operator ==(Object other) =>
      other is ParticleEffectFile &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

double _number(Object? json, double fallback) =>
    (json as num?)?.toDouble() ?? fallback;

(double, double, double) _vector(
  Object? json,
  (double, double, double) fallback,
) {
  if (json == null) return fallback;
  final l = json as List;
  return (
    (l[0] as num).toDouble(),
    (l[1] as num).toDouble(),
    (l[2] as num).toDouble(),
  );
}

T _named<T extends Enum>(List<T> values, Object? json, T fallback) {
  if (json == null) return fallback;
  for (final v in values) {
    if (v.name == json) return v;
  }
  throw FormatException('"$json" is not one of ${values.map((v) => v.name)}.');
}
