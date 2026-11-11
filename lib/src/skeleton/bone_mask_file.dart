/// Bone masks saved on their own (`.bonemask.json`): which bones of a
/// skeleton an animator layer or an action moves, and how much of each.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import 'humanoid_bone.dart';

/// Where a layer through a mask blends its rotations.
enum BoneMaskSpace {
  /// Each bone relative to its parent: a masked arm follows what the
  /// unmasked body under it does.
  local,

  /// Each bone in the model's space: a masked upper body keeps the way it
  /// faces in its own clip however the hips under it turn — an aim that
  /// stays on target over a run that sways.
  mesh;

  /// The space [raw] names; [local] for anything else.
  static BoneMaskSpace parse(Object? raw) => values.asNameMap()[raw] ?? local;
}

/// One rule of a [BoneMaskFile]: a bone (by node name) or a group of them,
/// and how much of the layer they take.
///
/// A [group] is a [HumanoidBodyPart] (`leftArm`) or a [HumanoidBone]
/// (`spine`), found through the model's rig: a body part covers its bones
/// and what hangs below them that is not part of another (a twist bone, a
/// sword in the hand). A [bone] is a node of the model, by name.
class BoneMaskEntry {
  /// A rule for [bone] or [group] (one of them), taking [weight].
  const BoneMaskEntry({
    this.bone = '',
    this.group = '',
    this.weight = 1,
    this.recursive = true,
    this.blendDepth = 0,
  });

  /// A node of the model, by name; empty when [group] is set.
  final String bone;

  /// A body part or a humanoid bone, by name; empty when [bone] is set.
  final String group;

  /// How much of the layer it takes, 0–1; 0 keeps the layer off it.
  final double weight;

  /// Whether every bone below it takes the same.
  final bool recursive;

  /// Over how many bones below it the weight rises to [weight] (Unreal's
  /// blend depth): the bone itself takes `1 / (blendDepth + 1)` of it, the
  /// next one down twice that, and so on. 0 for all of it at once.
  final int blendDepth;

  /// The body part [group] names, or null.
  HumanoidBodyPart? get bodyPart => HumanoidBodyPart.values.asNameMap()[group];

  /// The humanoid bone [group] names, or null.
  HumanoidBone? get humanoidBone => HumanoidBone.fromKey(group);

  /// What it shows as: its bone or group.
  String get label => bone.isNotEmpty ? bone : group;

  /// Reads [toJson]'s shape.
  factory BoneMaskEntry.fromJson(Map<String, dynamic> json) => BoneMaskEntry(
    bone: json['bone'] as String? ?? '',
    group: json['group'] as String? ?? '',
    weight: (json['weight'] as num?)?.toDouble() ?? 1,
    recursive: json['recursive'] as bool? ?? true,
    blendDepth: (json['blendDepth'] as num?)?.toInt() ?? 0,
  );

  /// This rule as JSON: its bone or group, and the rest when not the
  /// default.
  Map<String, dynamic> toJson() => {
    if (bone.isNotEmpty) 'bone': bone,
    if (group.isNotEmpty) 'group': group,
    if (weight != 1) 'weight': weight,
    if (!recursive) 'recursive': false,
    if (blendDepth != 0) 'blendDepth': blendDepth,
  };

  /// A copy with the given fields replaced.
  BoneMaskEntry copyWith({
    String? bone,
    String? group,
    double? weight,
    bool? recursive,
    int? blendDepth,
  }) => BoneMaskEntry(
    bone: bone ?? this.bone,
    group: group ?? this.group,
    weight: weight ?? this.weight,
    recursive: recursive ?? this.recursive,
    blendDepth: blendDepth ?? this.blendDepth,
  );

  @override
  bool operator ==(Object other) =>
      other is BoneMaskEntry &&
      other.bone == bone &&
      other.group == group &&
      other.weight == weight &&
      other.recursive == recursive &&
      other.blendDepth == blendDepth;

  @override
  int get hashCode => Object.hash(bone, group, weight, recursive, blendDepth);
}

/// A bone mask kept in its own file, which any number of animator layers and
/// actions name: the upper body for a strike over a run, the left arm for
/// a wave.
///
/// Every bone starts at [defaultWeight]; each of [entries] then sets the
/// bones it covers, a later entry over an earlier one. Groups (body parts,
/// humanoid bones) are found through the model's rig, so one mask fits
/// every humanoid. [rig] names the rig it was made against — a hint for
/// tools picking bones; the mask works on any model.
///
/// Saved as `.bonemask.json`.
class BoneMaskFile {
  /// A mask.
  const BoneMaskFile({
    this.entries = const [],
    this.defaultWeight = 0,
    this.space = BoneMaskSpace.local,
    this.rig = '',
  });

  /// The file ending of a bone mask.
  static const String extension = 'bonemask.json';

  /// The newest file format version this reads.
  static const int formatVersion = 1;

  /// Its rules, applied in order.
  final List<BoneMaskEntry> entries;

  /// What a bone no rule covers takes, 0–1.
  final double defaultWeight;

  /// Where a layer through it blends rotations.
  final BoneMaskSpace space;

  /// The rig (or model) it was made against; a hint for tools.
  final String rig;

  /// Whether [path] names a bone mask.
  static bool isMask(String path) => path.toLowerCase().endsWith('.$extension');

  /// What is wrong with it, in words; empty when nothing is.
  List<String> validate() {
    final problems = <String>[];
    if (defaultWeight < 0 || defaultWeight > 1) {
      problems.add('The default weight $defaultWeight is outside 0–1.');
    }
    for (final e in entries) {
      if (e.bone.isEmpty == e.group.isEmpty) {
        problems.add(
          e.bone.isEmpty
              ? 'A rule names no bone or group.'
              : 'Rule "${e.bone}" names both a bone and a group.',
        );
      } else if (e.group.isNotEmpty &&
          e.bodyPart == null &&
          e.humanoidBone == null) {
        problems.add('"${e.group}" is not a body part or a humanoid bone.');
      }
      if (e.weight < 0 || e.weight > 1) {
        problems.add('"${e.label}" takes ${e.weight}, outside 0–1.');
      }
      if (e.blendDepth < 0) {
        problems.add('"${e.label}" has a negative blend depth.');
      }
    }
    return problems;
  }

  /// The version [json] declares; 1 when it declares none.
  static int versionOf(Map json) =>
      readFormatVersion(json, 'version', kind: 'bone mask', missing: 1);

  /// Reads [toJson]'s shape. A file declaring a newer version than
  /// [formatVersion] throws an [UnsupportedFormatVersionException]; a
  /// value of the wrong type, a [FormatException].
  factory BoneMaskFile.fromJson(Map<String, dynamic> json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        'bone mask',
        version,
        formatVersion,
      );
    }
    return readingJson(
      'Bone mask',
      () => BoneMaskFile(
        entries: [
          for (final e in (json['entries'] as List?) ?? const [])
            if (e is Map) BoneMaskEntry.fromJson(e.cast<String, dynamic>()),
        ],
        defaultWeight: (json['default'] as num?)?.toDouble() ?? 0,
        space: BoneMaskSpace.parse(json['space']),
        rig: json['rig'] as String? ?? '',
      ),
    );
  }

  /// Reads [source], the text of a `.bonemask.json`, as [fromJson] does; a
  /// [FormatException] when it is not a JSON object.
  factory BoneMaskFile.parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic>) {
      throw FormatException('A bone mask is a JSON object.', source);
    }
    return BoneMaskFile.fromJson(json);
  }

  /// The `.bonemask.json` form: `version`, `entries`, and the rest when
  /// not the default.
  Map<String, dynamic> toJson() => {
    'version': formatVersion,
    if (rig.isNotEmpty) 'rig': rig,
    if (space != BoneMaskSpace.local) 'space': space.name,
    if (defaultWeight != 0) 'default': defaultWeight,
    'entries': [for (final e in entries) e.toJson()],
  };

  /// [toJson] as text indented by two spaces.
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// A copy with the given fields replaced.
  BoneMaskFile copyWith({
    List<BoneMaskEntry>? entries,
    double? defaultWeight,
    BoneMaskSpace? space,
    String? rig,
  }) => BoneMaskFile(
    entries: entries ?? this.entries,
    defaultWeight: defaultWeight ?? this.defaultWeight,
    space: space ?? this.space,
    rig: rig ?? this.rig,
  );

  @override
  bool operator ==(Object other) {
    if (other is! BoneMaskFile ||
        other.defaultWeight != defaultWeight ||
        other.space != space ||
        other.rig != rig ||
        other.entries.length != entries.length) {
      return false;
    }
    for (var i = 0; i < entries.length; i++) {
      if (other.entries[i] != entries[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(defaultWeight, space, rig, Object.hashAll(entries));
}
