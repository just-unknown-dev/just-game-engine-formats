/// The animation state machine's data: what an `.animator.json` holds.
///
/// A graph is states (each playing one clip), transitions between them that
/// fire when their conditions hold, and the parameters those conditions
/// read. It knows nothing of entities; the engine's `AnimatorSystem` runs
/// it.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import 'animator_blend_tree.dart';
import 'animator_parameter.dart';
import 'animator_state.dart';
import 'animator_transition.dart';

/// A whole state machine. Immutable: an editor replaces it.
class AnimatorGraph {
  /// A graph of [states] joined by [transitions] that read [parameters],
  /// starting in [entry]. Empty by default.
  const AnimatorGraph({
    this.parameters = const [],
    this.states = const [],
    this.transitions = const [],
    this.entry = '',
    this.atlasPath = '',
  });

  /// The newest file format version this reads. A graph is written as
  /// version 1 unless it uses a version 2 feature ([usesVersion2]), so
  /// files that don't need the new format stay byte for byte as they were.
  static const int formatVersion = 2;

  /// Whether it uses what version 1 can't hold: a crossfading transition
  /// or a blend tree.
  bool get usesVersion2 =>
      transitions.any((t) => t.duration > 0) ||
      states.any((s) => s.blend != null);

  /// The values its transitions' conditions read.
  final List<AnimatorParameter> parameters;

  /// Its states. The first is where an animator starts when [entry] is
  /// empty.
  final List<AnimatorState> states;

  /// Its transitions. Their order breaks ties of priority.
  final List<AnimatorTransition> transitions;

  /// The state an animator starts in; empty starts in the first.
  final String entry;

  /// The atlas the clips were picked from. A hint for tools — the entity's
  /// own sprite animation says what actually plays.
  final String atlasPath;

  // What a running animator looks up every frame, worked out once per
  // graph. A graph is not changed once made — an editor makes a new one —
  // but a list changed in place under it is noticed by its length.
  static final Expando<_GraphIndex> _indexes = Expando('AnimatorGraph index');

  _GraphIndex get _index {
    final known = _indexes[this];
    if (known != null && known.fits(this)) return known;
    return _indexes[this] = _GraphIndex(this);
  }

  /// The first state called [name], or null.
  AnimatorState? stateNamed(String name) => _index.states[name];

  /// The first parameter called [name], or null.
  AnimatorParameter? parameterNamed(String name) => _index.parameters[name];

  /// The transitions an animator in [state] may take, in the order they are
  /// tried: those from Any State (except into [state] itself), then
  /// [state]'s own; within each, the highest priority first and, among
  /// equals, the one listed first. Only transitions into a state that
  /// exists. Worked out once per state.
  List<AnimatorTransition> transitionsFrom(String state) =>
      _index.from.putIfAbsent(state, () => _order(state));

  List<AnimatorTransition> _order(String state) {
    final all = transitions;
    int rank(int i) => all[i].isFromAny ? 0 : 1;
    final order =
        [
          for (var i = 0; i < all.length; i++)
            if (stateNamed(all[i].to) != null &&
                (all[i].isFromAny ? all[i].to != state : all[i].from == state))
              i,
        ]..sort((a, b) {
          if (rank(a) != rank(b)) return rank(a) - rank(b);
          final byPriority = all[b].priority.compareTo(all[a].priority);
          return byPriority != 0 ? byPriority : a - b;
        });
    return List.unmodifiable([for (final i in order) all[i]]);
  }

  /// Where an animator starts: [entry], else the first state.
  AnimatorState? get entryState =>
      stateNamed(entry) ?? (states.isEmpty ? null : states.first);

  /// What is wrong with this graph, in words an author can act on: its
  /// states and their names, the entry, transitions to and from states that
  /// don't exist or that test missing parameters, and its blend trees and
  /// crossfades. Empty when nothing is.
  List<String> validate() {
    final problems = <String>[];
    final names = <String>{};
    for (final s in states) {
      if (s.name.isEmpty) problems.add('A state has no name.');
      if (!names.add(s.name)) problems.add('Two states are named "${s.name}".');
      final tree = s.blend;
      if (tree == null) continue;
      final axes = [
        tree.parameter,
        if (tree.type == AnimatorBlendType.twoD) tree.parameterY,
      ];
      for (final name in axes) {
        final type = parameterNamed(name)?.type;
        if (type == null) {
          problems.add(
            'State "${s.name}" blends by "$name", which is not a parameter.',
          );
        } else if (type != AnimatorParameterType.float &&
            type != AnimatorParameterType.int) {
          problems.add(
            'State "${s.name}" blends by "$name", which is not a number.',
          );
        }
      }
      if (tree.motions.isEmpty) {
        problems.add('State "${s.name}" has a blend tree with no motions.');
      }
      if (tree.motions.any((m) => m.clip.isEmpty)) {
        problems.add('State "${s.name}" has a blend motion with no clip.');
      }
    }
    if (entry.isNotEmpty && stateNamed(entry) == null) {
      problems.add('The entry state "$entry" does not exist.');
    }
    for (final t in transitions) {
      if (!t.isFromAny && stateNamed(t.from) == null) {
        problems.add('A transition leaves "${t.from}", which does not exist.');
      }
      if (stateNamed(t.to) == null) {
        problems.add('A transition goes to "${t.to}", which does not exist.');
      }
      if (t.conditions.isEmpty && !t.hasExitTime) {
        problems.add(
          '${t.from} → ${t.to} has no conditions and no exit time, so it '
          'fires at once.',
        );
      }
      for (final c in t.conditions) {
        if (parameterNamed(c.parameter) == null) {
          problems.add(
            '${t.from} → ${t.to} tests "${c.parameter}", which is not a '
            'parameter.',
          );
        }
      }
      if (t.duration < 0) {
        problems.add('${t.from} → ${t.to} has a negative duration.');
      }
    }
    return problems;
  }

  /// The version [json] declares; 1 when it declares none, as a hand-made
  /// file may not. Throws a [FormatException] when `version` is not a whole
  /// number from 0 up.
  static int versionOf(Map json) =>
      readFormatVersion(json, 'version', kind: 'animator graph', missing: 1);

  /// Reads the `.animator.json` form ([toJson]'s shape). Missing lists are
  /// empty and entries that are not maps are skipped.
  ///
  /// A file declaring a newer version than [formatVersion] throws an
  /// [UnsupportedFormatVersionException] rather than be misread, and a
  /// broken one — a `version` that is not a whole number, a value of the
  /// wrong type such as a number for a state's name — a [FormatException].
  factory AnimatorGraph.fromJson(Map<String, dynamic> json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        'animator graph',
        version,
        formatVersion,
      );
    }
    return readingJson('Animator graph', () => AnimatorGraph._fromJson(json));
  }

  factory AnimatorGraph._fromJson(Map<String, dynamic> json) => AnimatorGraph(
    parameters: [
      for (final p in (json['parameters'] as List?) ?? const [])
        if (p is Map) AnimatorParameter.fromJson(p.cast<String, dynamic>()),
    ],
    states: [
      for (final s in (json['states'] as List?) ?? const [])
        if (s is Map) AnimatorState.fromJson(s.cast<String, dynamic>()),
    ],
    transitions: [
      for (final t in (json['transitions'] as List?) ?? const [])
        if (t is Map) AnimatorTransition.fromJson(t.cast<String, dynamic>()),
    ],
    entry: json['entry'] as String? ?? '',
    atlasPath: json['atlas'] as String? ?? '',
  );

  /// Reads [source], the text of an `.animator.json`, as [fromJson] does.
  /// Throws a [FormatException] when it is not JSON, not a JSON object, or
  /// broken as [fromJson] says (an [UnsupportedFormatVersionException] when
  /// it is from a newer engine).
  factory AnimatorGraph.parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic>) {
      throw FormatException('An animator graph is a JSON object.', source);
    }
    return AnimatorGraph.fromJson(json);
  }

  /// The `.animator.json` form: `version` ([formatVersion]), `atlas` when
  /// set, `entry`, `parameters`, `states` and `transitions`.
  Map<String, dynamic> toJson() => {
    'version': usesVersion2 ? 2 : 1,
    if (atlasPath.isNotEmpty) 'atlas': atlasPath,
    'entry': entry,
    'parameters': [for (final p in parameters) p.toJson()],
    'states': [for (final s in states) s.toJson()],
    'transitions': [for (final t in transitions) t.toJson()],
  };

  /// [toJson] as text indented by two spaces: what an `.animator.json`
  /// file holds.
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// A copy with the given fields replaced; the lists are shared, not
  /// copied.
  AnimatorGraph copyWith({
    List<AnimatorParameter>? parameters,
    List<AnimatorState>? states,
    List<AnimatorTransition>? transitions,
    String? entry,
    String? atlasPath,
  }) => AnimatorGraph(
    parameters: parameters ?? this.parameters,
    states: states ?? this.states,
    transitions: transitions ?? this.transitions,
    entry: entry ?? this.entry,
    atlasPath: atlasPath ?? this.atlasPath,
  );
}

/// A graph's lookups by name, and the order its transitions are tried in.
class _GraphIndex {
  _GraphIndex(AnimatorGraph graph)
    : _states = graph.states.length,
      _parameters = graph.parameters.length,
      _transitions = graph.transitions.length {
    for (final state in graph.states) {
      states.putIfAbsent(state.name, () => state);
    }
    for (final parameter in graph.parameters) {
      parameters.putIfAbsent(parameter.name, () => parameter);
    }
  }

  final int _states;
  final int _parameters;
  final int _transitions;
  final Map<String, AnimatorState> states = {};
  final Map<String, AnimatorParameter> parameters = {};
  final Map<String, List<AnimatorTransition>> from = {};

  bool fits(AnimatorGraph graph) =>
      graph.states.length == _states &&
      graph.parameters.length == _parameters &&
      graph.transitions.length == _transitions;
}
