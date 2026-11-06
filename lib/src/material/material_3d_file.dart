import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

/// What a [Material3DFile] is.
enum Material3DKind {
  /// Lit by the scene's lights: a colour, how metal and how rough, maps.
  lit,

  /// Up to four other materials' colours blended by a mesh's vertex
  /// colours (red, green, blue, alpha) — what terrain is painted with.
  layered,
}

/// How a [Material3DFile]'s maps are laid over a surface.
enum Material3DUv {
  /// As the mesh's own coordinates say.
  natural,

  /// Repeated [Material3DFile.tilingX] times a metre along the mesh, however
  /// big it is drawn.
  metres,

  /// Projected from the world along the surface's main direction: no seams
  /// between pieces built side by side.
  world,
}

/// How a [Material3DFile] treats what is behind it.
enum Material3DAlpha {
  /// Solid: nothing behind it shows.
  opaque,

  /// Each pixel either drawn or not, by whether its alpha reaches
  /// [Material3DFile.alphaCutoff]: leaves, fences, grass.
  cutout,

  /// Blended with what is behind it by [Material3DFile.opacity] and the
  /// colour map's alpha: glass, water.
  blend,
}

/// A material saved in its own file (`*.material.json`), which 3-D shapes
/// and models refer to by path: change it once and everything drawn with
/// it changes.
///
/// Colours are 32-bit ARGB in sRGB, as a scene saves them. Maps are
/// project paths; an empty one is not used. Every field has a default, so
/// a file need only say what differs.
///
/// A **variant** names a [parent] material and keeps only what it changes
/// ([overrides], by JSON key); everything else comes from the parent. Read
/// one through [MaterialChain] (or [resolve]) before drawing with it.
final class Material3DFile {
  /// A material with every value given, or its default: a white, rough,
  /// solid, lit surface with no maps, and no parent.
  const Material3DFile({
    this.kind = Material3DKind.lit,
    this.color = 0xFFFFFFFF,
    this.metallic = 0,
    this.roughness = 0.75,
    this.emission = 0xFF000000,
    this.emissionStrength = 1,
    this.alpha = Material3DAlpha.opaque,
    this.opacity = 1,
    this.alphaCutoff = 0.5,
    this.unlit = false,
    this.doubleSided = false,
    this.colorMap = '',
    this.metalRoughMap = '',
    this.normalMap = '',
    this.occlusionMap = '',
    this.emissionMap = '',
    this.normalScale = 1,
    this.occlusionStrength = 1,
    this.tilingX = 1,
    this.tilingY = 1,
    this.offsetX = 0,
    this.offsetY = 0,
    this.rotation = 0,
    this.uv = Material3DUv.natural,
    this.layers = const [],
    this.parent = '',
    this.overrides = const {},
  });

  /// The version this writes, and the newest it reads.
  static const int formatVersion = 1;

  /// How files of this format end.
  static const String ending = '.material.json';

  /// The most layers a [Material3DKind.layered] material blends.
  static const int maxLayers = 4;

  /// Every key a material saves, in the order it saves them: what a
  /// variant can override.
  static const List<String> keys = [
    'kind',
    'color',
    'metallic',
    'roughness',
    'emission',
    'emissionStrength',
    'alpha',
    'opacity',
    'alphaCutoff',
    'unlit',
    'doubleSided',
    'colorMap',
    'metalRoughMap',
    'normalMap',
    'occlusionMap',
    'emissionMap',
    'normalScale',
    'occlusionStrength',
    'tiling',
    'offset',
    'rotation',
    'uv',
    'layers',
  ];

  /// The keys a game may change per entity as it runs — from code, the
  /// inspector or the Timeline — with [withValues]: colours and numbers,
  /// never maps, layers or switches.
  static const List<String> animatableKeys = [
    'color',
    'metallic',
    'roughness',
    'emission',
    'emissionStrength',
    'opacity',
    'alphaCutoff',
    'normalScale',
    'occlusionStrength',
    'tiling',
    'offset',
    'rotation',
  ];

  /// Lit, or layered from other materials.
  final Material3DKind kind;

  /// The base colour (ARGB, sRGB); multiplies [colorMap].
  final int color;

  /// How metal (0-1) and how rough (0-1); multiply [metalRoughMap].
  final double metallic, roughness;

  /// The glow colour (ARGB, sRGB).
  final int emission;

  /// How strong [emission] glows.
  final double emissionStrength;

  /// How it treats what is behind it.
  final Material3DAlpha alpha;

  /// [Material3DAlpha.blend]: how solid (0-1).
  final double opacity;

  /// [Material3DAlpha.cutout]: the alpha (0-1) a pixel needs to be drawn.
  final double alphaCutoff;

  /// Drawn in its own colour, unlit by the scene.
  final bool unlit;

  /// Both sides of each face drawn.
  final bool doubleSided;

  /// The maps: colour, metal (blue) and rough (green), normal, occlusion,
  /// glow. Paths; empty for none.
  final String colorMap, metalRoughMap, normalMap, occlusionMap, emissionMap;

  /// How strongly [normalMap] bends the light.
  final double normalScale;

  /// How much [occlusionMap] darkens (0-1).
  final double occlusionStrength;

  /// How many times the maps repeat across a surface — or, with
  /// [Material3DUv.metres] and [Material3DUv.world], across a metre.
  final double tilingX, tilingY;

  /// How far the maps are moved along the surface, in repeats.
  final double offsetX, offsetY;

  /// How far the maps are turned, in degrees.
  final double rotation;

  /// How the maps are laid over a surface.
  final Material3DUv uv;

  /// [Material3DKind.layered]: the materials blended, by path, at most
  /// [maxLayers]: weighed by a mesh's vertex red, green, blue and alpha.
  /// An empty path is a slot left empty — no layer on that channel.
  final List<String> layers;

  /// The material this one is a variant of, by path; empty for none.
  final String parent;

  /// A variant's own keys (from [keys]); the rest come from [parent].
  /// Ignored when there is no parent.
  final Set<String> overrides;

  /// Whether it is a variant of another material.
  bool get isVariant => parent.isNotEmpty;

  /// Whether [path] names a 3-D material file.
  static bool isMaterial3DPath(String path) =>
      path.toLowerCase().endsWith(ending);

  /// What is wrong with it, for a person; empty when nothing is. Never
  /// throws.
  List<String> validate() => [
    for (final (name, v) in [
      ('metallic', metallic),
      ('roughness', roughness),
      ('opacity', opacity),
      ('alphaCutoff', alphaCutoff),
      ('occlusionStrength', occlusionStrength),
    ])
      if (!v.isFinite || v < 0 || v > 1)
        '"$name" is ${_shown(v)}; it goes from 0 to 1.',
    if (!emissionStrength.isFinite || emissionStrength < 0)
      '"emissionStrength" is ${_shown(emissionStrength)}; it cannot be below 0.',
    for (final (name, v) in [('tilingX', tilingX), ('tilingY', tilingY)])
      if (!v.isFinite || v <= 0) '"$name" is ${_shown(v)}; it must be above 0.',
    for (final (name, v) in [
      ('offsetX', offsetX),
      ('offsetY', offsetY),
      ('rotation', rotation),
    ])
      if (!v.isFinite) '"$name" is ${_shown(v)}; it must be a number.',
    if (opacity < 1 && alpha != Material3DAlpha.blend)
      'Its opacity is ${_shown(opacity)}, which only counts when it blends '
          '("alpha": "blend").',
    // An empty slot is no layer: a slot is a vertex colour's channel, so one
    // left empty between others is meant.
    if (kind == Material3DKind.layered && layers.every((l) => l.isEmpty))
      'A layered material blends layers, and this one has none.',
    if (layers.length > maxLayers)
      'It blends ${layers.length} layers; at most $maxLayers are drawn.',
    for (final layer in layers)
      if (layer.isNotEmpty && !isMaterial3DPath(layer))
        'Layer "$layer" is not a $ending file.',
    if (isVariant && !isMaterial3DPath(parent))
      'Its parent "$parent" is not a $ending file.',
    for (final key in overrides)
      if (!keys.contains(key))
        'It overrides "$key", which a material does not have.',
  ];

  /// [v] as a person reads it, the same on every platform: `2`, not `2.0`.
  static String _shown(double v) =>
      v.isFinite && v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  /// The format version [json] declares (1 when it declares none).
  static int versionOf(Map json) =>
      readFormatVersion(json, 'formatVersion', kind: 'material', missing: 1);

  /// Reads a saved material. Throws an [UnsupportedFormatVersionException]
  /// for one newer than this reads, a [FormatException] for one that is
  /// broken.
  factory Material3DFile.fromJson(Map json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        'material',
        version,
        formatVersion,
      );
    }
    return readingJson('Material', () => _fromJson(json));
  }

  /// Reads [source], a material file's text.
  factory Material3DFile.parse(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('This material is not JSON: ${e.message}');
    }
    if (json is! Map) {
      throw const FormatException('A material file holds a JSON object.');
    }
    return Material3DFile.fromJson(json);
  }

  static Material3DFile _fromJson(Map json) {
    double number(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    String text(String key) => json[key] as String? ?? '';
    T named<T extends Enum>(List<T> values, String key, T fallback) {
      final name = json[key] as String?;
      if (name == null) return fallback;
      for (final v in values) {
        if (v.name == name) return v;
      }
      throw FormatException(
        '"$key" is "$name", which is none of ${values.map((v) => v.name).join(', ')}.',
      );
    }

    (double, double) pair(String key, double fallback) {
      final list = json[key] as List?;
      if (list == null) return (fallback, fallback);
      if (list.length != 2) {
        throw FormatException('"$key" holds two numbers, not ${list.length}.');
      }
      return ((list[0] as num).toDouble(), (list[1] as num).toDouble());
    }

    final (tilingX, tilingY) = pair('tiling', 1);
    final (offsetX, offsetY) = pair('offset', 0);
    final parent = text('parent');
    return Material3DFile(
      kind: named(Material3DKind.values, 'kind', Material3DKind.lit),
      color: (json['color'] as num?)?.toInt() ?? 0xFFFFFFFF,
      metallic: number('metallic', 0),
      roughness: number('roughness', 0.75),
      emission: (json['emission'] as num?)?.toInt() ?? 0xFF000000,
      emissionStrength: number('emissionStrength', 1),
      alpha: named(Material3DAlpha.values, 'alpha', Material3DAlpha.opaque),
      opacity: number('opacity', 1),
      alphaCutoff: number('alphaCutoff', 0.5),
      unlit: json['unlit'] as bool? ?? false,
      doubleSided: json['doubleSided'] as bool? ?? false,
      colorMap: text('colorMap'),
      metalRoughMap: text('metalRoughMap'),
      normalMap: text('normalMap'),
      occlusionMap: text('occlusionMap'),
      emissionMap: text('emissionMap'),
      normalScale: number('normalScale', 1),
      occlusionStrength: number('occlusionStrength', 1),
      tilingX: tilingX,
      tilingY: tilingY,
      offsetX: offsetX,
      offsetY: offsetY,
      rotation: number('rotation', 0),
      uv: named(Material3DUv.values, 'uv', Material3DUv.natural),
      layers: [
        for (final l in json['layers'] as List? ?? const []) l as String,
      ],
      parent: parent,
      overrides: parent.isEmpty
          ? const {}
          : {
              for (final k in keys)
                if (json.containsKey(k)) k,
            },
    );
  }

  /// Every key with its value, defaults included.
  Map<String, dynamic> _all() => {
    'kind': kind.name,
    'color': color,
    'metallic': metallic,
    'roughness': roughness,
    'emission': emission,
    'emissionStrength': emissionStrength,
    'alpha': alpha.name,
    'opacity': opacity,
    'alphaCutoff': alphaCutoff,
    'unlit': unlit,
    'doubleSided': doubleSided,
    'colorMap': colorMap,
    'metalRoughMap': metalRoughMap,
    'normalMap': normalMap,
    'occlusionMap': occlusionMap,
    'emissionMap': emissionMap,
    'normalScale': normalScale,
    'occlusionStrength': occlusionStrength,
    'tiling': [tilingX, tilingY],
    'offset': [offsetX, offsetY],
    'rotation': rotation,
    'uv': uv.name,
    'layers': [...layers],
  };

  /// As saved: the version, then only what differs from the defaults — or,
  /// for a variant, its parent and every key it overrides.
  Map<String, dynamic> toJson() {
    final all = _all();
    if (isVariant) {
      return {
        'formatVersion': formatVersion,
        'parent': parent,
        for (final k in keys)
          if (overrides.contains(k)) k: all[k],
      };
    }
    final defaults = const Material3DFile()._all();
    return {
      'formatVersion': formatVersion,
      for (final k in keys)
        if (jsonEncode(all[k]) != jsonEncode(defaults[k])) k: all[k],
    };
  }

  /// The file's text: indented JSON with a newline at the end.
  String encode() =>
      '${const JsonEncoder.withIndent('  ').convert(toJson())}\n';

  /// Every file it uses: its maps, the layers' files and its parent.
  List<String> get paths => [
    for (final p in [
      colorMap,
      metalRoughMap,
      normalMap,
      occlusionMap,
      emissionMap,
    ])
      if (p.isNotEmpty) p,
    for (final l in layers)
      if (l.isNotEmpty) l,
    if (isVariant) parent,
  ];

  /// This variant drawn over [base], its parent already resolved: [base]
  /// with this file's [overrides] laid on top. Not a variant any more.
  Material3DFile resolve(Material3DFile base) {
    if (!isVariant) return this;
    final mine = _all();
    final merged = {...base._all(), for (final k in overrides) k: mine[k]};
    return Material3DFile._fromJson(merged);
  }

  /// This material with [values] (by key, from [animatableKeys], shaped as
  /// a file saves them: `color` an ARGB number, `tiling` `[x, y]` — or one
  /// of a pair's numbers alone, `tiling#0`) laid on top: what an entity's
  /// overrides draw. A key it does not know, or a
  /// value of the wrong type, is left out.
  Material3DFile withValues(Map<String, Object?> values) {
    if (values.isEmpty) return this;
    final merged = _all();
    for (final MapEntry(:key, :value) in values.entries) {
      // One number of a pair on its own (as a timeline keys it):
      // `tiling#0`.
      final hash = key.indexOf('#');
      if (hash >= 0 && value is num) {
        final pair = key.substring(0, hash);
        final i = int.tryParse(key.substring(hash + 1));
        if ((pair == 'tiling' || pair == 'offset') && (i == 0 || i == 1)) {
          final now = [...(merged[pair] as List)];
          now[i!] = value.toDouble();
          merged[pair] = now;
        }
        continue;
      }
      if (!animatableKeys.contains(key) || value == null) continue;
      final fits = switch (key) {
        'color' || 'emission' => value is num,
        'tiling' || 'offset' =>
          value is List && value.length == 2 && value.every((v) => v is num),
        _ => value is num,
      };
      if (fits) merged[key] = value;
    }
    return Material3DFile._fromJson(
      merged,
    ).copyWith(parent: parent, overrides: overrides);
  }

  /// [edited] keeping, as a variant, every key it changed as an override.
  ///
  /// [edited] is a [copyWith] of [shown] — what was on screen: this variant
  /// resolved over its parents, so a value set equal to this file's own
  /// default still counts — or of this file when [shown] is null.
  Material3DFile withEdit(Material3DFile edited, {Material3DFile? shown}) {
    if (!isVariant) return edited;
    final before = (shown ?? this)._all();
    final after = edited._all();
    return edited.copyWith(
      parent: parent,
      overrides: {
        ...overrides,
        for (final k in keys)
          if (jsonEncode(before[k]) != jsonEncode(after[k])) k,
      },
    );
  }

  /// This variant without its own [key]: the parent's value shows again.
  Material3DFile withoutOverride(String key) =>
      copyWith(overrides: {...overrides}..remove(key));

  /// A copy with the values given replaced.
  Material3DFile copyWith({
    Material3DKind? kind,
    int? color,
    double? metallic,
    double? roughness,
    int? emission,
    double? emissionStrength,
    Material3DAlpha? alpha,
    double? opacity,
    double? alphaCutoff,
    bool? unlit,
    bool? doubleSided,
    String? colorMap,
    String? metalRoughMap,
    String? normalMap,
    String? occlusionMap,
    String? emissionMap,
    double? normalScale,
    double? occlusionStrength,
    double? tilingX,
    double? tilingY,
    double? offsetX,
    double? offsetY,
    double? rotation,
    Material3DUv? uv,
    List<String>? layers,
    String? parent,
    Set<String>? overrides,
  }) => Material3DFile(
    kind: kind ?? this.kind,
    color: color ?? this.color,
    metallic: metallic ?? this.metallic,
    roughness: roughness ?? this.roughness,
    emission: emission ?? this.emission,
    emissionStrength: emissionStrength ?? this.emissionStrength,
    alpha: alpha ?? this.alpha,
    opacity: opacity ?? this.opacity,
    alphaCutoff: alphaCutoff ?? this.alphaCutoff,
    unlit: unlit ?? this.unlit,
    doubleSided: doubleSided ?? this.doubleSided,
    colorMap: colorMap ?? this.colorMap,
    metalRoughMap: metalRoughMap ?? this.metalRoughMap,
    normalMap: normalMap ?? this.normalMap,
    occlusionMap: occlusionMap ?? this.occlusionMap,
    emissionMap: emissionMap ?? this.emissionMap,
    normalScale: normalScale ?? this.normalScale,
    occlusionStrength: occlusionStrength ?? this.occlusionStrength,
    tilingX: tilingX ?? this.tilingX,
    tilingY: tilingY ?? this.tilingY,
    offsetX: offsetX ?? this.offsetX,
    offsetY: offsetY ?? this.offsetY,
    rotation: rotation ?? this.rotation,
    uv: uv ?? this.uv,
    layers: layers ?? this.layers,
    parent: parent ?? this.parent,
    overrides: overrides ?? this.overrides,
  );

  @override
  bool operator ==(Object other) =>
      other is Material3DFile &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}
