import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

/// A decal saved in its own file (`*.decal.json`): a mark laid on whatever
/// surfaces it lands on — a bullet hole, a scorch mark, a crack, a road
/// arrow — cut from those surfaces' own triangles, lit as they are.
///
/// Game code places one where something happened; a scene places one with
/// a component. Sizes are metres, angles degrees, times seconds; every
/// field has a default, so a file need only say what differs.
final class DecalFile {
  /// A decal; every value has a default.
  const DecalFile({
    this.sprite = 'bulletHole',
    this.texture = '',
    this.normalTexture = '',
    this.size = (0.1, 0.1),
    this.aspect = 1,
    this.depth = 0.08,
    this.rotation = (0, 360),
    this.color = 0xFFFFFFFF,
    this.opacity = 1,
    this.roughness = -1,
    this.metallic = -1,
    this.normalStrength = 1,
    this.lifetime = 0,
    this.fadeIn = 0,
    this.fadeOut = 0.6,
    this.angleFade = (65, 85),
    this.onMoving = true,
    this.projected = false,
  });

  /// The newest format this reads and writes.
  static const int formatVersion = 1;

  /// The end of a decal's file name.
  static const String ending = '.decal.json';

  /// Whether [path] names a decal file.
  static bool isDecalPath(String path) => path.toLowerCase().endsWith(ending);

  /// A built-in decal the engine makes (`bulletHole`, `bulletHoleMetal`,
  /// `dent`, `crack`, `scorch`, `splat`, `grime`, `puddle`, `scratches`,
  /// `footprint`, `leak`, `arrow`, `stripe`); not used when [texture] is
  /// set. One naming several variants has one chosen at random.
  final String sprite;

  /// A project image drawn instead of [sprite]: colour, its shape in alpha.
  final String texture;

  /// [texture]'s normal map; none for a flat one.
  final String normalTexture;

  /// How wide, metres: chosen at random between the two.
  final (double, double) size;

  /// Height over width.
  final double aspect;

  /// How far it reaches into (and out of) what it lands on, metres: what a
  /// rough surface needs to be wholly covered, short enough not to reach
  /// the far side of a thin wall.
  final double depth;

  /// Its turn about the surface, degrees: chosen at random between the two.
  final (double, double) rotation;

  /// A tint, 32-bit ARGB (sRGB).
  final int color;

  /// How much shows, 0–1.
  final double opacity;

  /// How rough it is, 0–1; below 0 the sprite's own.
  final double roughness;

  /// How metal it is, 0–1; below 0 the sprite's own.
  final double metallic;

  /// How strongly its normal map shapes the light: 0 flat.
  final double normalStrength;

  /// Seconds it stays; 0 until newer decals push it out.
  final double lifetime;

  /// Seconds it takes to appear.
  final double fadeIn;

  /// Seconds it takes to go.
  final double fadeOut;

  /// Between these angles (degrees between the decal's facing and a
  /// surface's) it fades out on that surface; beyond the second it is not
  /// laid there at all: no smears down the side of a box.
  final (double, double) angleFade;

  /// Whether it is laid on moving things (a falling target, a crate),
  /// moving with them; when false, only on what stays put.
  final bool onMoving;

  /// Whether, where the engine can afford it (desktops), it is projected
  /// onto whatever is drawn in its box each frame rather than cut from the
  /// triangles of what it lies on: nothing to cut, so as cheap to place on
  /// terrain, grass and tiles drawn in batches, or a mesh of a million
  /// triangles, as on a wall. A projected decal only darkens (its colour
  /// multiplied in, no normal map, roughness or metal), lies on anything
  /// passing through its box, and needs a built-in [sprite]. Where it lies
  /// on something moving, or the engine cannot afford it, it is cut as
  /// usual.
  final bool projected;

  /// This decal with the values given changed.
  DecalFile copyWith({
    String? sprite,
    String? texture,
    String? normalTexture,
    (double, double)? size,
    double? aspect,
    double? depth,
    (double, double)? rotation,
    int? color,
    double? opacity,
    double? roughness,
    double? metallic,
    double? normalStrength,
    double? lifetime,
    double? fadeIn,
    double? fadeOut,
    (double, double)? angleFade,
    bool? onMoving,
    bool? projected,
  }) => DecalFile(
    sprite: sprite ?? this.sprite,
    texture: texture ?? this.texture,
    normalTexture: normalTexture ?? this.normalTexture,
    size: size ?? this.size,
    aspect: aspect ?? this.aspect,
    depth: depth ?? this.depth,
    rotation: rotation ?? this.rotation,
    color: color ?? this.color,
    opacity: opacity ?? this.opacity,
    roughness: roughness ?? this.roughness,
    metallic: metallic ?? this.metallic,
    normalStrength: normalStrength ?? this.normalStrength,
    lifetime: lifetime ?? this.lifetime,
    fadeIn: fadeIn ?? this.fadeIn,
    fadeOut: fadeOut ?? this.fadeOut,
    angleFade: angleFade ?? this.angleFade,
    onMoving: onMoving ?? this.onMoving,
    projected: projected ?? this.projected,
  );

  /// What is wrong with it, for a person.
  List<String> validate() => [
    if (size.$1 <= 0 || size.$2 < size.$1)
      'Its size must be above 0, the smallest first.',
    if (depth <= 0) 'Its depth must be above 0.',
    if (aspect <= 0) 'Its aspect must be above 0.',
    if (angleFade.$2 < angleFade.$1) 'Its angle fade must end after it starts.',
    if (lifetime < 0 || fadeIn < 0 || fadeOut < 0)
      'Its times must not be below 0.',
  ];

  static const DecalFile _defaults = DecalFile();

  /// The format version [json] declares (1 when it declares none).
  static int versionOf(Map json) =>
      readFormatVersion(json, 'formatVersion', kind: 'decal', missing: 1);

  /// Reads a saved decal. Throws an [UnsupportedFormatVersionException] for
  /// one newer than this reads, a [FormatException] for one that is broken.
  factory DecalFile.fromJson(Map json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException('decal', version, formatVersion);
    }
    return readingJson('Decal', () {
      final d = _defaults;
      double number(String key, double fallback) =>
          (json[key] as num?)?.toDouble() ?? fallback;
      return DecalFile(
        sprite: json['sprite'] as String? ?? d.sprite,
        texture: json['texture'] as String? ?? '',
        normalTexture: json['normalTexture'] as String? ?? '',
        size: _pair(json['size'], d.size),
        aspect: number('aspect', d.aspect),
        depth: number('depth', d.depth),
        rotation: _pair(json['rotation'], d.rotation),
        color: json['color'] == null ? d.color : _colour(json['color']),
        opacity: number('opacity', d.opacity).clamp(0.0, 1.0),
        roughness: number('roughness', d.roughness),
        metallic: number('metallic', d.metallic),
        normalStrength: number('normalStrength', d.normalStrength),
        lifetime: number('lifetime', d.lifetime),
        fadeIn: number('fadeIn', d.fadeIn),
        fadeOut: number('fadeOut', d.fadeOut),
        angleFade: _pair(json['angleFade'], d.angleFade),
        onMoving: json['onMoving'] as bool? ?? d.onMoving,
        projected: json['projected'] as bool? ?? d.projected,
      );
    });
  }

  /// Reads [source], a decal file's text.
  factory DecalFile.parse(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('This decal is not JSON: ${e.message}');
    }
    if (json is! Map) {
      throw const FormatException('A decal file holds a JSON object.');
    }
    return DecalFile.fromJson(json);
  }

  /// As saved: the version, then what differs from the defaults.
  Map<String, Object> toJson() {
    final d = _defaults;
    List<double> pair((double, double) p) => [p.$1, p.$2];
    return {
      'formatVersion': formatVersion,
      if (sprite != d.sprite) 'sprite': sprite,
      if (texture.isNotEmpty) 'texture': texture,
      if (normalTexture.isNotEmpty) 'normalTexture': normalTexture,
      if (size != d.size) 'size': pair(size),
      if (aspect != d.aspect) 'aspect': aspect,
      if (depth != d.depth) 'depth': depth,
      if (rotation != d.rotation) 'rotation': pair(rotation),
      if (color != d.color)
        'color':
            '#${(color & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0').toUpperCase()}',
      if (opacity != d.opacity) 'opacity': opacity,
      if (roughness != d.roughness) 'roughness': roughness,
      if (metallic != d.metallic) 'metallic': metallic,
      if (normalStrength != d.normalStrength) 'normalStrength': normalStrength,
      if (lifetime != d.lifetime) 'lifetime': lifetime,
      if (fadeIn != d.fadeIn) 'fadeIn': fadeIn,
      if (fadeOut != d.fadeOut) 'fadeOut': fadeOut,
      if (angleFade != d.angleFade) 'angleFade': pair(angleFade),
      if (onMoving != d.onMoving) 'onMoving': onMoving,
      if (projected != d.projected) 'projected': projected,
    };
  }

  /// The file's text: indented JSON with a newline at the end.
  String encode() =>
      '${const JsonEncoder.withIndent('  ').convert(toJson())}\n';

  @override
  bool operator ==(Object other) =>
      other is DecalFile && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  /// A number (both ends) or `[a, b]`.
  static (double, double) _pair(Object? json, (double, double) fallback) {
    if (json == null) return fallback;
    if (json is num) return (json.toDouble(), json.toDouble());
    final l = json as List;
    return ((l[0] as num).toDouble(), (l[1] as num).toDouble());
  }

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
}
