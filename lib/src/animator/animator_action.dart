/// Actions: clips game code plays on an animator's slot layer, over
/// whatever its states are doing — Unreal's montages.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import 'animator_events.dart';
import 'animator_layer.dart';
import 'animator_state.dart';

/// A stretch of an action's clip, by name: a combo's second swing, a
/// charge that loops until it is let go.
class AnimatorActionSection {
  /// The section [name], from [from] to [to] through the clip (0–1); then
  /// [next], or round again when it [loop]s, else the action ends.
  const AnimatorActionSection({
    required this.name,
    this.from = 0,
    this.to = 1,
    this.next = '',
    this.loop = false,
  });

  /// What game code jumps to it by.
  final String name;

  /// Where it starts, 0–1 through the clip.
  final double from;

  /// Where it ends, 0–1 through the clip.
  final double to;

  /// The section played after it; empty for none. Game code can say
  /// another as it plays (a combo's next swing).
  final String next;

  /// Whether it plays round again until game code says otherwise.
  final bool loop;

  /// Reads [toJson]'s shape.
  factory AnimatorActionSection.fromJson(Map<String, dynamic> json) =>
      AnimatorActionSection(
        name: json['name'] as String? ?? '',
        from: (json['from'] as num?)?.toDouble() ?? 0,
        to: (json['to'] as num?)?.toDouble() ?? 1,
        next: json['next'] as String? ?? '',
        loop: json['loop'] as bool? ?? false,
      );

  /// `name`, `from`, `to`, and the rest when set.
  Map<String, dynamic> toJson() => {
    'name': name,
    'from': from,
    'to': to,
    if (next.isNotEmpty) 'next': next,
    if (loop) 'loop': true,
  };

  /// A copy with the given fields replaced.
  AnimatorActionSection copyWith({
    String? name,
    double? from,
    double? to,
    String? next,
    bool? loop,
  }) => AnimatorActionSection(
    name: name ?? this.name,
    from: from ?? this.from,
    to: to ?? this.to,
    next: next ?? this.next,
    loop: loop ?? this.loop,
  );
}

/// A clip game code plays on a slot layer (`AnimatorLayer.slot`) over what
/// the animator's states are doing: an attack, an emote, a door opened.
/// It fades in, plays its [sections] — or the whole clip — and fades out,
/// sending [events] and opening [windows] on the way. Unreal's montage.
/// Saved as `.animaction.json`.
class AnimatorAction {
  /// [clip], played at [speed], faded in over [fadeIn] and out over
  /// [fadeOut] seconds.
  const AnimatorAction({
    required this.clip,
    this.name = '',
    this.speed = 1,
    this.fadeIn = 0.1,
    this.fadeOut = 0.15,
    this.slot = '',
    this.sections = const [],
    this.events = const [],
    this.windows = const [],
    this.tags = const [],
    this.atlasPath = '',
    this.mask = const AnimatorMask(),
    this.mirror = false,
  });

  /// The file ending of an action.
  static const String extension = 'animaction.json';

  /// The newest file format version this reads.
  static const int formatVersion = 1;

  /// The clip it plays.
  final String clip;

  /// Whether [clip] plays with left and right swapped (a 3-D model's,
  /// through its rig).
  final bool mirror;

  /// What it is called — in a state's path while it plays, and when it
  /// ends; [clip] when empty.
  final String name;

  /// How fast it plays; 1 is as authored.
  final double speed;

  /// Seconds it fades in over.
  final double fadeIn;

  /// Seconds before its end it starts fading out over.
  final double fadeOut;

  /// The slot layer it plays on by default (by name); empty for the
  /// graph's first.
  final String slot;

  /// Its named stretches, in order; none plays the whole clip as one.
  final List<AnimatorActionSection> sections;

  /// Names sent as the clip passes a moment of it (0–1).
  final List<AnimatorEvent> events;

  /// Stretches of the clip that are open while it is inside them.
  final List<AnimatorWindow> windows;

  /// Words game code asks about while it plays.
  final List<String> tags;

  /// The atlas or 3-D model the clip was picked from. A hint for tools.
  final String atlasPath;

  /// The bones it moves while it plays — a wave on the left arm only — in
  /// place of its slot layer's own mask; empty for the layer's.
  final AnimatorMask mask;

  /// [name], or [clip] when it has none.
  String get title => name.isEmpty ? clip : name;

  /// The section called [section], or null.
  AnimatorActionSection? sectionNamed(String section) {
    for (final s in sections) {
      if (s.name == section) return s;
    }
    return null;
  }

  /// The state it plays as: its clip, once through, sending its events.
  AnimatorState get state => AnimatorState(
    name: title,
    clip: clip,
    mirror: mirror,
    speed: speed,
    loop: false,
    events: events,
    windows: windows,
    tags: tags,
  );

  /// Whether [path] names an action rather than a clip.
  static bool isAction(String path) =>
      path.toLowerCase().endsWith('.$extension');

  /// What is wrong with it, in words; empty when nothing is.
  List<String> validate() {
    final problems = <String>[];
    if (clip.trim().isEmpty) problems.add('The action plays no clip.');
    if (!(speed > 0)) problems.add('The action plays at speed $speed.');
    if (fadeIn < 0 || fadeOut < 0) {
      problems.add('The action fades over a negative time.');
    }
    final names = <String>{};
    for (final s in sections) {
      if (s.name.trim().isEmpty) {
        problems.add('A section has no name.');
      } else if (!names.add(s.name)) {
        problems.add('Two sections are called "${s.name}".');
      }
      if (s.from < 0 || s.to > 1 || s.from >= s.to) {
        problems.add(
          'Section "${s.name}" runs from ${s.from} to ${s.to}: it needs '
          '0 ≤ from < to ≤ 1.',
        );
      }
    }
    for (final s in sections) {
      if (s.next.isNotEmpty && !names.contains(s.next)) {
        problems.add(
          'Section "${s.name}" goes on to "${s.next}", which is not a '
          'section.',
        );
      }
    }
    for (final e in events) {
      if (e.at < 0 || e.at > 1) {
        problems.add('Event "${e.name}" is at ${e.at}, outside the clip.');
      }
    }
    return problems;
  }

  /// The version [json] declares; 1 when it declares none.
  static int versionOf(Map json) =>
      readFormatVersion(json, 'version', kind: 'action', missing: 1);

  /// Reads [toJson]'s shape. A file declaring a newer version than
  /// [formatVersion] throws an [UnsupportedFormatVersionException]; a
  /// value of the wrong type, a [FormatException].
  factory AnimatorAction.fromJson(Map<String, dynamic> json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException('action', version, formatVersion);
    }
    List<T> list<T>(String key, T Function(Map<String, dynamic>) read) => [
      for (final e in (json[key] as List?) ?? const [])
        if (e is Map) read(e.cast<String, dynamic>()),
    ];
    return readingJson(
      'Action',
      () => AnimatorAction(
        clip: json['clip'] as String? ?? '',
        name: json['name'] as String? ?? '',
        speed: (json['speed'] as num?)?.toDouble() ?? 1,
        fadeIn: (json['fadeIn'] as num?)?.toDouble() ?? 0.1,
        fadeOut: (json['fadeOut'] as num?)?.toDouble() ?? 0.15,
        slot: json['slot'] as String? ?? '',
        sections: list('sections', AnimatorActionSection.fromJson),
        events: list('events', AnimatorEvent.fromJson),
        windows: list('windows', AnimatorWindow.fromJson),
        tags: [
          for (final t in (json['tags'] as List?) ?? const [])
            if (t is String) t,
        ],
        atlasPath: json['atlas'] as String? ?? '',
        mask: json['mask'] is Map
            ? AnimatorMask.fromJson(
                (json['mask'] as Map).cast<String, dynamic>(),
              )
            : const AnimatorMask(),
        mirror: json['mirror'] as bool? ?? false,
      ),
    );
  }

  /// Reads [source], the text of an `.animaction.json`, as [fromJson]
  /// does; a [FormatException] when it is not a JSON object.
  factory AnimatorAction.parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic>) {
      throw FormatException('An action is a JSON object.', source);
    }
    return AnimatorAction.fromJson(json);
  }

  /// The `.animaction.json` form: `version`, `clip`, and the rest when not
  /// the default.
  Map<String, dynamic> toJson() => {
    'version': formatVersion,
    'clip': clip,
    if (mirror) 'mirror': true,
    if (name.isNotEmpty) 'name': name,
    if (speed != 1) 'speed': speed,
    'fadeIn': fadeIn,
    'fadeOut': fadeOut,
    if (slot.isNotEmpty) 'slot': slot,
    if (atlasPath.isNotEmpty) 'atlas': atlasPath,
    if (!mask.isEmpty || mask.meshSpace) 'mask': mask.toJson(),
    if (tags.isNotEmpty) 'tags': tags,
    if (sections.isNotEmpty) 'sections': [for (final s in sections) s.toJson()],
    if (events.isNotEmpty) 'events': [for (final e in events) e.toJson()],
    if (windows.isNotEmpty) 'windows': [for (final w in windows) w.toJson()],
  };

  /// [toJson] as text indented by two spaces.
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// A copy with the given fields replaced.
  AnimatorAction copyWith({
    String? clip,
    String? name,
    double? speed,
    double? fadeIn,
    double? fadeOut,
    String? slot,
    List<AnimatorActionSection>? sections,
    List<AnimatorEvent>? events,
    List<AnimatorWindow>? windows,
    List<String>? tags,
    String? atlasPath,
    AnimatorMask? mask,
    bool? mirror,
  }) => AnimatorAction(
    clip: clip ?? this.clip,
    name: name ?? this.name,
    speed: speed ?? this.speed,
    fadeIn: fadeIn ?? this.fadeIn,
    fadeOut: fadeOut ?? this.fadeOut,
    slot: slot ?? this.slot,
    sections: sections ?? this.sections,
    events: events ?? this.events,
    windows: windows ?? this.windows,
    tags: tags ?? this.tags,
    atlasPath: atlasPath ?? this.atlasPath,
    mask: mask ?? this.mask,
    mirror: mirror ?? this.mirror,
  );
}
