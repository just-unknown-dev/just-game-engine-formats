/// Override sets: one animator graph's logic with another character's
/// clips — what an `.animoverride.json` holds. Unity's Animator Override
/// Controller.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import 'animator_graph.dart';

/// A graph to run, and the clips to play in place of its own: every
/// goblin running the knight's graph with goblin clips. An animator names
/// the set where it would name a graph.
class AnimatorOverrideSet {
  /// The graph at [graphPath], playing [clips] (graph clip → this set's
  /// clip) in place of its own.
  const AnimatorOverrideSet({
    required this.graphPath,
    this.clips = const {},
    this.atlasPath = '',
    this.modelPath = '',
  });

  /// The file ending of an override set.
  static const String extension = 'animoverride.json';

  /// The newest file format version this reads.
  static const int formatVersion = 1;

  /// The `.animator.json` whose logic runs.
  final String graphPath;

  /// Clips to play in place of the graph's: a clip it names → the one to
  /// play. A clip it does not name plays as the graph says.
  final Map<String, String> clips;

  /// The atlas the clips were picked from. A hint for tools.
  final String atlasPath;

  /// The 3-D model the clips were picked from. A hint for tools.
  final String modelPath;

  /// The clip played for the graph's [clip].
  String clipFor(String clip) {
    final mapped = clips[clip];
    return mapped == null || mapped.isEmpty ? clip : mapped;
  }

  /// [graph] playing this set's clips: what an animator naming the set
  /// runs.
  AnimatorGraph applyTo(AnimatorGraph graph) =>
      clips.isEmpty ? graph : graph.mapClips(clipFor);

  /// Whether [path] names an override set rather than a graph.
  static bool isOverrideSet(String path) =>
      path.toLowerCase().endsWith('.$extension');

  /// The version [json] declares; 1 when it declares none.
  static int versionOf(Map json) =>
      readFormatVersion(json, 'version', kind: 'override set', missing: 1);

  /// Reads [toJson]'s shape. A file declaring a newer version than
  /// [formatVersion] throws an [UnsupportedFormatVersionException]; a
  /// value of the wrong type, a [FormatException].
  factory AnimatorOverrideSet.fromJson(Map<String, dynamic> json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        'override set',
        version,
        formatVersion,
      );
    }
    return readingJson(
      'Override set',
      () => AnimatorOverrideSet(
        graphPath: json['graph'] as String? ?? '',
        clips: {
          for (final e in ((json['clips'] as Map?) ?? const {}).entries)
            if (e.key is String && e.value is String)
              e.key as String: e.value as String,
        },
        atlasPath: json['atlas'] as String? ?? '',
        modelPath: json['model'] as String? ?? '',
      ),
    );
  }

  /// Reads [source], the text of an `.animoverride.json`, as [fromJson]
  /// does; a [FormatException] when it is not a JSON object.
  factory AnimatorOverrideSet.parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic>) {
      throw FormatException('An override set is a JSON object.', source);
    }
    return AnimatorOverrideSet.fromJson(json);
  }

  /// The `.animoverride.json` form: `version`, `graph`, `clips`, and the
  /// hints when set.
  Map<String, dynamic> toJson() => {
    'version': formatVersion,
    'graph': graphPath,
    if (atlasPath.isNotEmpty) 'atlas': atlasPath,
    if (modelPath.isNotEmpty) 'model': modelPath,
    'clips': clips,
  };

  /// [toJson] as text indented by two spaces.
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// A copy with the given fields replaced.
  AnimatorOverrideSet copyWith({
    String? graphPath,
    Map<String, String>? clips,
    String? atlasPath,
    String? modelPath,
  }) => AnimatorOverrideSet(
    graphPath: graphPath ?? this.graphPath,
    clips: clips ?? this.clips,
    atlasPath: atlasPath ?? this.atlasPath,
    modelPath: modelPath ?? this.modelPath,
  );
}
