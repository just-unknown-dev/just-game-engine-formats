/// The animation state machine's data: what an `.animator.json` holds.
///
/// A graph is states (each playing one clip), transitions between them that
/// fire when their conditions hold, and the parameters those conditions
/// read. It knows nothing of entities; the engine's `AnimatorSystem` runs
/// it.
///
/// Format 3 adds, all optional: sub-machines, conduits, aliases, entry
/// transitions and comments in any machine, and layers — machines that run
/// beside the base one and go over it.
library;

import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import 'animator_layer.dart';
import 'animator_machine.dart';
import 'animator_parameter.dart';
import 'animator_root_motion.dart';
import 'animator_state.dart';
import 'animator_transition.dart';

/// A whole state machine. Immutable: an editor replaces it.
///
/// Its own [states], [transitions], [entry], [machines], [conduits],
/// [aliases], [entryTransitions] and [comments] are the base layer's
/// machine ([base]); [layers] are the ones over it.
class AnimatorGraph {
  /// A graph of [states] joined by [transitions] that read [parameters],
  /// starting in [entry]. Empty by default.
  const AnimatorGraph({
    this.parameters = const [],
    this.states = const [],
    this.transitions = const [],
    this.entry = '',
    this.atlasPath = '',
    this.machines = const [],
    this.conduits = const [],
    this.aliases = const [],
    this.entryTransitions = const [],
    this.comments = const [],
    this.layers = const [],
    this.rootMotion,
  });

  /// The newest file format version this reads. A graph is written as the
  /// lowest version that holds it ([neededVersion]), so files that don't
  /// need a newer format stay byte for byte as they were.
  static const int formatVersion = 3;

  /// What the base layer is called: it has no name of its own in the file.
  static const String baseLayerName = 'Base Layer';

  /// The lowest format version that holds it: 3 with any format 3 feature
  /// (layers, sub-machines, conduits, aliases, entry transitions, comments,
  /// a format 3 field of a state, transition or blend tree), 2 with a
  /// crossfading transition or a blend tree, else 1.
  int get neededVersion {
    var v = base.neededVersion;
    if (layers.isNotEmpty || rootMotion != null) v = 3;
    return v;
  }

  /// Whether, and how, its 3-D clips move the character; null when they
  /// don't. A format 3 feature.
  final AnimatorRootMotion? rootMotion;

  /// Whether it uses what version 1 can't hold.
  @Deprecated('Use neededVersion >= 2.')
  bool get usesVersion2 => neededVersion >= 2;

  /// The values its transitions' conditions read, shared by every layer.
  final List<AnimatorParameter> parameters;

  /// The base layer's states. The first is where an animator starts when
  /// [entry] is empty.
  final List<AnimatorState> states;

  /// The base layer's transitions. Their order breaks ties of priority.
  final List<AnimatorTransition> transitions;

  /// The state an animator starts in; empty starts in the first.
  final String entry;

  /// The atlas the clips were picked from. A hint for tools — the entity's
  /// own sprite animation says what actually plays.
  final String atlasPath;

  /// The base layer's sub-machines. A format 3 feature.
  final List<AnimatorMachine> machines;

  /// The base layer's conduits. A format 3 feature.
  final List<AnimatorConduit> conduits;

  /// The base layer's aliases. A format 3 feature.
  final List<AnimatorAlias> aliases;

  /// Where the base layer starts when their conditions hold, before
  /// [entry]. A format 3 feature.
  final List<AnimatorEntryTransition> entryTransitions;

  /// Notes on the base layer's canvas. A format 3 feature.
  final List<AnimatorComment> comments;

  /// The layers over the base one, bottom first. A format 3 feature.
  final List<AnimatorLayer> layers;

  // What a running animator looks up every frame, worked out once per
  // graph. A graph is not changed once made — an editor makes a new one —
  // but a list changed in place under it is noticed by its length.
  static final Expando<_GraphIndex> _indexes = Expando('AnimatorGraph index');
  static final Expando<AnimatorMachine> _bases = Expando('AnimatorGraph base');

  _GraphIndex get _index {
    final known = _indexes[this];
    if (known != null && known.fits(this)) return known;
    return _indexes[this] = _GraphIndex(this);
  }

  /// The base layer's machine: this graph's own states, transitions and
  /// the rest. It shares their lists.
  AnimatorMachine get base => _bases[this] ??= AnimatorMachine(
    states: states,
    transitions: transitions,
    entry: entry,
    machines: machines,
    conduits: conduits,
    aliases: aliases,
    entryTransitions: entryTransitions,
    comments: comments,
  );

  /// Every layer, the base one ([baseLayerName], weight 1, over nothing)
  /// first.
  List<AnimatorLayer> get allLayers => [
    AnimatorLayer(name: baseLayerName, machine: base),
    ...layers,
  ];

  /// The layer at [index] of [allLayers].
  AnimatorLayer layerAt(int index) => index == 0
      ? AnimatorLayer(name: baseLayerName, machine: base)
      : layers[index - 1];

  /// A copy with the layer at [index] of [allLayers] replaced by [layer].
  /// The base layer takes only [layer]'s machine: its name, weight,
  /// blending and mask are fixed.
  AnimatorGraph withLayer(int index, AnimatorLayer layer) {
    if (index == 0) return withBase(layer.machine);
    return copyWith(
      layers: [
        for (var i = 0; i < layers.length; i++)
          i == index - 1 ? layer : layers[i],
      ],
    );
  }

  /// A copy with the base layer's machine replaced by [machine] (its name
  /// and place are dropped).
  AnimatorGraph withBase(AnimatorMachine machine) => copyWith(
    states: machine.states,
    transitions: machine.transitions,
    entry: machine.entry,
    machines: machine.machines,
    conduits: machine.conduits,
    aliases: machine.aliases,
    entryTransitions: machine.entryTransitions,
    comments: machine.comments,
  );

  /// The first base layer state called [name], or null. A state inside a
  /// sub-machine is the base machine's `stateAt(path)`.
  AnimatorState? stateNamed(String name) => _index.states[name];

  /// The first parameter called [name], or null.
  AnimatorParameter? parameterNamed(String name) => _index.parameters[name];

  /// The base layer's transitions an animator in [state] may take, in the
  /// order they are tried: those from Any State (except into [state]
  /// itself), then [state]'s own; within each, the highest priority first
  /// and, among equals, the one listed first. Only transitions into a state
  /// that exists. Worked out once per state.
  ///
  /// The flat, format 2 view of the base layer; a graph with sub-machines,
  /// conduits or aliases is run through its machines instead.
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

  /// Every parameter its layers read or write, by name, each once.
  Set<String> get usedParameters => {
    for (final l in allLayers) ...[
      ...l.machine.parameters,
      if (l.weightParam.isNotEmpty) l.weightParam,
    ],
  };

  /// Every clip its layers' states can play, each once.
  Set<String> get clips => {for (final l in allLayers) ...l.machine.clips};

  /// Every clip it can play as its states play them — mirrored where they
  /// say — what a model has to have ready.
  Set<String> get playedClips => {
    for (final l in allLayers) ...l.machine.playedClips,
  };

  /// What is wrong with this graph, in words an author can act on: its
  /// states and their names, the entry, transitions to and from states that
  /// don't exist or that test missing parameters, its blend trees and
  /// crossfades — and, format 3, its sub-machines, conduits, aliases and
  /// layers. Empty when nothing is. A layer's problems start with its name.
  List<String> validate() {
    AnimatorParameterType? type(String name) => parameterNamed(name)?.type;
    final problems = base.validate(type);
    final names = <String>{baseLayerName};
    var timelines = 0;
    final playing = <String>[];
    for (final l in allLayers) {
      if (l.machine.allStates.any((s) => s.state.timeline.isNotEmpty)) {
        timelines++;
        playing.add(l.name);
      }
    }
    for (final l in layers) {
      final at = 'Layer "${l.name}": ';
      if (l.name.isEmpty) {
        problems.add('A layer has no name.');
      } else if (!names.add(l.name)) {
        problems.add('Two layers are named "${l.name}".');
      }
      if (l.weight < 0 || l.weight > 1) {
        problems.add('${at}its weight ${l.weight} is outside 0–1.');
      }
      if (l.weightParam.isNotEmpty) {
        final t = type(l.weightParam);
        if (t == null) {
          problems.add(
            '${at}it is weighted by "${l.weightParam}", which is not a '
            'parameter.',
          );
        } else if (t != AnimatorParameterType.float &&
            t != AnimatorParameterType.int) {
          problems.add(
            '${at}it is weighted by "${l.weightParam}", which is not a '
            'number.',
          );
        }
      }
      for (final p in l.machine.validate(type)) {
        problems.add('$at$p');
      }
    }
    if (timelines > 1) {
      problems.add(
        'Only one layer may play timelines (an entity has one Timeline '
        'Player), and ${playing.map((n) => '"$n"').join(', ')} do.',
      );
    }
    return problems;
  }

  /// A copy with the parameter [from] called [to], and every condition,
  /// blend tree, speed, cycle offset, driver and layer weight that read it
  /// reading it still, in every layer and machine.
  AnimatorGraph renameParameter(String from, String to) {
    if (from == to) return this;
    String rename(String p) => p == from ? to : p;
    return copyWith(
      parameters: [
        for (final p in parameters) p.name == from ? p.copyWith(name: to) : p,
      ],
      layers: [
        for (final l in layers)
          l.copyWith(
            weightParam: rename(l.weightParam),
            machine: l.machine.renameParameters(rename),
          ),
      ],
    ).withBase(base.renameParameters(rename));
  }

  /// A copy with the node [from] renamed [to] in the machine at [machine]
  /// (a path, empty for the layer's own) of the layer at [layer] of
  /// [allLayers], and every name and path in that layer that led to it
  /// leading to it still.
  AnimatorGraph renameNode(
    String from,
    String to, {
    int layer = 0,
    String machine = '',
  }) {
    final l = layerAt(layer);
    return withLayer(
      layer,
      l.copyWith(machine: l.machine.renameAt(machine, from, to)),
    );
  }

  /// A copy playing the clips [map] gives for its own, in every layer —
  /// how an override set swaps one character's clips for another's.
  AnimatorGraph mapClips(String Function(String clip) map) => copyWith(
    layers: [
      for (final l in layers) l.copyWith(machine: l.machine.mapClips(map)),
    ],
  ).withBase(base.mapClips(map));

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

  factory AnimatorGraph._fromJson(Map<String, dynamic> json) {
    final base = AnimatorMachine.fromJson({
      ...json,
      'name': '',
      'x': 0,
      'y': 0,
    });
    return AnimatorGraph(
      parameters: [
        for (final p in (json['parameters'] as List?) ?? const [])
          if (p is Map) AnimatorParameter.fromJson(p.cast<String, dynamic>()),
      ],
      states: base.states,
      transitions: base.transitions,
      entry: base.entry,
      atlasPath: json['atlas'] as String? ?? '',
      machines: base.machines,
      conduits: base.conduits,
      aliases: base.aliases,
      entryTransitions: base.entryTransitions,
      comments: base.comments,
      layers: [
        for (final l in (json['layers'] as List?) ?? const [])
          if (l is Map) AnimatorLayer.fromJson(l.cast<String, dynamic>()),
      ],
      rootMotion: json['rootMotion'] is Map
          ? AnimatorRootMotion.fromJson(
              (json['rootMotion'] as Map).cast<String, dynamic>(),
            )
          : null,
    );
  }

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

  /// The `.animator.json` form: `version` ([neededVersion]), `atlas` when
  /// set, `entry`, `parameters`, `states` and `transitions`; the base
  /// layer's format 3 lists and `layers` only when it has any.
  Map<String, dynamic> toJson() {
    final contents = base.contentsToJson()
      ..remove('entry')
      ..remove('states')
      ..remove('transitions');
    return {
      'version': neededVersion,
      if (atlasPath.isNotEmpty) 'atlas': atlasPath,
      'entry': entry,
      'parameters': [for (final p in parameters) p.toJson()],
      'states': [for (final s in states) s.toJson()],
      'transitions': [for (final t in transitions) t.toJson()],
      ...contents,
      if (layers.isNotEmpty) 'layers': [for (final l in layers) l.toJson()],
      if (rootMotion != null) 'rootMotion': rootMotion!.toJson(),
    };
  }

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
    List<AnimatorMachine>? machines,
    List<AnimatorConduit>? conduits,
    List<AnimatorAlias>? aliases,
    List<AnimatorEntryTransition>? entryTransitions,
    List<AnimatorComment>? comments,
    List<AnimatorLayer>? layers,
    AnimatorRootMotion? rootMotion,
    bool clearRootMotion = false,
  }) => AnimatorGraph(
    parameters: parameters ?? this.parameters,
    states: states ?? this.states,
    transitions: transitions ?? this.transitions,
    entry: entry ?? this.entry,
    atlasPath: atlasPath ?? this.atlasPath,
    machines: machines ?? this.machines,
    conduits: conduits ?? this.conduits,
    aliases: aliases ?? this.aliases,
    entryTransitions: entryTransitions ?? this.entryTransitions,
    comments: comments ?? this.comments,
    layers: layers ?? this.layers,
    rootMotion: clearRootMotion ? null : rootMotion ?? this.rootMotion,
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
