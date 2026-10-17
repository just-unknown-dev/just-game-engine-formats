import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';

/// What a [MaterialFile] is.
enum MaterialKind {
  /// Lit by the scene's lights: a colour, how metal and how rough, maps.
  lit,

  /// Up to four other materials' colours blended by a mesh's vertex
  /// colours (red, green, blue, alpha) — what terrain is painted with.
  layered,
}

/// How a [MaterialFile]'s maps are laid over a surface.
enum MaterialUv {
  /// As the mesh's own coordinates say.
  natural,

  /// Repeated [MaterialFile.tilingX] times a metre along the mesh, however
  /// big it is drawn.
  metres,

  /// Projected from the world along the surface's main direction: no seams
  /// between pieces built side by side.
  world,
}

/// A material saved in its own file (`*.material.json`), which 3-D shapes
/// and models refer to by path: change it once and everything drawn with
/// it changes.
///
/// Colours are 32-bit ARGB in sRGB, as a scene saves them. Maps are
/// project paths; an empty one is not used. Every field has a default, so
/// a file need only say what differs.
final class MaterialFile {
  const MaterialFile({
    this.kind = MaterialKind.lit,
    this.color = 0xFFFFFFFF,
    this.metallic = 0,
    this.roughness = 0.75,
    this.emission = 0xFF000000,
    this.emissionStrength = 1,
    this.opacity = 1,
    this.unlit = false,
    this.doubleSided = false,
    this.colorMap = '',
    this.metalRoughMap = '',
    this.normalMap = '',
    this.occlusionMap = '',
    this.emissionMap = '',
    this.normalScale = 1,
    this.tilingX = 1,
    this.tilingY = 1,
    this.uv = MaterialUv.natural,
    this.layers = const [],
  });

  /// The version this writes, and the newest it reads.
  static const int formatVersion = 1;

  /// How files of this format end.
  static const String ending = '.material.json';

  /// The most layers a [MaterialKind.layered] material blends.
  static const int maxLayers = 4;

  final MaterialKind kind;

  /// The base colour (ARGB, sRGB); multiplies [colorMap].
  final int color;

  /// How metal (0-1) and how rough (0-1); multiply [metalRoughMap].
  final double metallic, roughness;

  /// The glow colour (ARGB, sRGB) and how strong it is.
  final int emission;
  final double emissionStrength;

  /// How solid (0-1): below 1 it is blended with what is behind it.
  final double opacity;

  /// Drawn in its own colour, unlit by the scene.
  final bool unlit;

  /// Both sides of each face drawn.
  final bool doubleSided;

  /// The maps: colour, metal (blue) and rough (green), normal, occlusion,
  /// glow. Paths; empty for none.
  final String colorMap, metalRoughMap, normalMap, occlusionMap, emissionMap;

  /// How strongly [normalMap] bends the light.
  final double normalScale;

  /// How many times the maps repeat across a surface — or, with
  /// [MaterialUv.metres] and [MaterialUv.world], across a metre.
  final double tilingX, tilingY;

  final MaterialUv uv;

  /// [MaterialKind.layered]: the materials blended, by path, at most
  /// [maxLayers]: weighed by a mesh's vertex red, green, blue and alpha.
  final List<String> layers;

  /// Whether [path] names a material file.
  static bool isMaterialPath(String path) => path.toLowerCase().endsWith(ending);

  /// What is wrong with it, for a person; empty when nothing is. Never
  /// throws.
  List<String> validate() => [
    for (final (name, v) in [
      ('metallic', metallic),
      ('roughness', roughness),
      ('opacity', opacity),
    ])
      if (!v.isFinite || v < 0 || v > 1) '"$name" is $v; it goes from 0 to 1.',
    if (!emissionStrength.isFinite || emissionStrength < 0)
      '"emissionStrength" is $emissionStrength; it cannot be below 0.',
    for (final (name, v) in [('tilingX', tilingX), ('tilingY', tilingY)])
      if (!v.isFinite || v <= 0) '"$name" is $v; it must be above 0.',
    if (kind == MaterialKind.layered && layers.isEmpty)
      'A layered material blends layers, and this one has none.',
    if (layers.length > maxLayers)
      'It blends ${layers.length} layers; at most $maxLayers are drawn.',
    for (final layer in layers)
      if (!isMaterialPath(layer)) 'Layer "$layer" is not a $ending file.',
  ];

  /// The format version [json] declares (1 when it declares none).
  static int versionOf(Map json) =>
      readFormatVersion(json, 'formatVersion', kind: 'material', missing: 1);

  /// Reads a saved material. Throws an [UnsupportedFormatVersionException]
  /// for one newer than this reads, a [FormatException] for one that is
  /// broken.
  factory MaterialFile.fromJson(Map json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException('material', version, formatVersion);
    }
    return readingJson('Material', () => _fromJson(json));
  }

  /// Reads [source], a material file's text.
  factory MaterialFile.parse(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('This material is not JSON: ${e.message}');
    }
    if (json is! Map) {
      throw const FormatException('A material file holds a JSON object.');
    }
    return MaterialFile.fromJson(json);
  }

  static MaterialFile _fromJson(Map json) {
    double number(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    String text(String key) => json[key] as String? ?? '';
    T named<T extends Enum>(List<T> values, String key, T fallback) {
      final name = json[key] as String?;
      if (name == null) return fallback;
      for (final v in values) {
        if (v.name == name) return v;
      }
      throw FormatException('"$key" is "$name", which is none of ${values.map((v) => v.name).join(', ')}.');
    }

    final tiling = json['tiling'] as List?;
    return MaterialFile(
      kind: named(MaterialKind.values, 'kind', MaterialKind.lit),
      color: (json['color'] as num?)?.toInt() ?? 0xFFFFFFFF,
      metallic: number('metallic', 0),
      roughness: number('roughness', 0.75),
      emission: (json['emission'] as num?)?.toInt() ?? 0xFF000000,
      emissionStrength: number('emissionStrength', 1),
      opacity: number('opacity', 1),
      unlit: json['unlit'] as bool? ?? false,
      doubleSided: json['doubleSided'] as bool? ?? false,
      colorMap: text('colorMap'),
      metalRoughMap: text('metalRoughMap'),
      normalMap: text('normalMap'),
      occlusionMap: text('occlusionMap'),
      emissionMap: text('emissionMap'),
      normalScale: number('normalScale', 1),
      tilingX: tiling == null ? 1 : (tiling[0] as num).toDouble(),
      tilingY: tiling == null ? 1 : (tiling[1] as num).toDouble(),
      uv: named(MaterialUv.values, 'uv', MaterialUv.natural),
      layers: [for (final l in json['layers'] as List? ?? const []) l as String],
    );
  }

  /// As saved: only what differs from the defaults, after the version.
  Map<String, dynamic> toJson() {
    const d = MaterialFile();
    return {
      'formatVersion': formatVersion,
      if (kind != d.kind) 'kind': kind.name,
      if (color != d.color) 'color': color,
      if (metallic != d.metallic) 'metallic': metallic,
      if (roughness != d.roughness) 'roughness': roughness,
      if (emission != d.emission) 'emission': emission,
      if (emissionStrength != d.emissionStrength) 'emissionStrength': emissionStrength,
      if (opacity != d.opacity) 'opacity': opacity,
      if (unlit) 'unlit': true,
      if (doubleSided) 'doubleSided': true,
      if (colorMap.isNotEmpty) 'colorMap': colorMap,
      if (metalRoughMap.isNotEmpty) 'metalRoughMap': metalRoughMap,
      if (normalMap.isNotEmpty) 'normalMap': normalMap,
      if (occlusionMap.isNotEmpty) 'occlusionMap': occlusionMap,
      if (emissionMap.isNotEmpty) 'emissionMap': emissionMap,
      if (normalScale != d.normalScale) 'normalScale': normalScale,
      if (tilingX != 1 || tilingY != 1) 'tiling': [tilingX, tilingY],
      if (uv != d.uv) 'uv': uv.name,
      if (layers.isNotEmpty) 'layers': [...layers],
    };
  }

  /// The file's text: indented JSON with a newline at the end.
  String encode() => '${const JsonEncoder.withIndent('  ').convert(toJson())}\n';

  /// Every map it uses, and the layers' files.
  List<String> get paths => [
    for (final p in [colorMap, metalRoughMap, normalMap, occlusionMap, emissionMap])
      if (p.isNotEmpty) p,
    ...layers,
  ];

  MaterialFile copyWith({
    MaterialKind? kind,
    int? color,
    double? metallic,
    double? roughness,
    int? emission,
    double? emissionStrength,
    double? opacity,
    bool? unlit,
    bool? doubleSided,
    String? colorMap,
    String? metalRoughMap,
    String? normalMap,
    String? occlusionMap,
    String? emissionMap,
    double? normalScale,
    double? tilingX,
    double? tilingY,
    MaterialUv? uv,
    List<String>? layers,
  }) => MaterialFile(
    kind: kind ?? this.kind,
    color: color ?? this.color,
    metallic: metallic ?? this.metallic,
    roughness: roughness ?? this.roughness,
    emission: emission ?? this.emission,
    emissionStrength: emissionStrength ?? this.emissionStrength,
    opacity: opacity ?? this.opacity,
    unlit: unlit ?? this.unlit,
    doubleSided: doubleSided ?? this.doubleSided,
    colorMap: colorMap ?? this.colorMap,
    metalRoughMap: metalRoughMap ?? this.metalRoughMap,
    normalMap: normalMap ?? this.normalMap,
    occlusionMap: occlusionMap ?? this.occlusionMap,
    emissionMap: emissionMap ?? this.emissionMap,
    normalScale: normalScale ?? this.normalScale,
    tilingX: tilingX ?? this.tilingX,
    tilingY: tilingY ?? this.tilingY,
    uv: uv ?? this.uv,
    layers: layers ?? this.layers,
  );

  @override
  bool operator ==(Object other) =>
      other is MaterialFile && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}
