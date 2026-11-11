/// State machines inside a graph: a layer's, and the sub-machines nested in
/// it, with their conduits, aliases and comments. Format 3 features — a
/// graph without them is one flat machine, as format 2 was.
library;

import '../foundation/json_reading.dart';
import 'animator_blend_tree.dart';
import 'animator_driver.dart';
import 'animator_parameter.dart';
import 'animator_state.dart';
import 'animator_transition.dart';

/// What a name in a machine stands for.
enum AnimatorNodeKind {
  /// A state, playing a clip.
  state,

  /// A sub-machine: entered by its entry, left by its exit.
  machine,

  /// A conduit: a branch passed straight through.
  conduit,

  /// An alias: stands for a set of states as the source of transitions.
  alias,
}

/// A branch a transition passes straight through: entering it tries its
/// own transitions at once, and the way in is taken only if one of them
/// holds. Unreal's conduit. A format 3 feature.
class AnimatorConduit {
  /// A conduit called [name], drawn at ([x], [y]).
  const AnimatorConduit({required this.name, this.x = 0, this.y = 0});

  /// What transitions call it.
  final String name;

  /// Where the node sits in a graph editor.
  final double x;

  /// Where the node sits in a graph editor.
  final double y;

  /// Reads [toJson]'s shape.
  factory AnimatorConduit.fromJson(Map<String, dynamic> json) =>
      AnimatorConduit(
        name: json['name'] as String? ?? '',
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
      );

  /// This conduit as JSON: `name`, `x` and `y`.
  Map<String, dynamic> toJson() => {'name': name, 'x': x, 'y': y};

  /// A copy with the given fields replaced.
  AnimatorConduit copyWith({String? name, double? x, double? y}) =>
      AnimatorConduit(name: name ?? this.name, x: x ?? this.x, y: y ?? this.y);
}

/// A node that stands for a set of a machine's states (or all of them) as
/// the source of transitions: a transition from it can leave any state it
/// covers. Unreal's state alias — Any State, narrowed. A format 3 feature.
class AnimatorAlias {
  /// An alias called [name] for [states] — or for every state of its
  /// machine with [all] — drawn at ([x], [y]).
  const AnimatorAlias({
    required this.name,
    this.states = const [],
    this.all = false,
    this.x = 0,
    this.y = 0,
  });

  /// What transitions call it.
  final String name;

  /// The states and sub-machines it stands for, by name in its machine (or
  /// by path into a sub-machine). A sub-machine stands for every state in
  /// it.
  final List<String> states;

  /// Stands for every state of its machine, sub-machines' included.
  final bool all;

  /// Where the node sits in a graph editor.
  final double x;

  /// Where the node sits in a graph editor.
  final double y;

  /// Whether it covers the state at [path] (from its machine).
  bool covers(String path) {
    if (all) return true;
    for (final s in states) {
      if (path == s || path.startsWith('$s${AnimatorMachine.separator}')) {
        return true;
      }
    }
    return false;
  }

  /// Reads [toJson]'s shape.
  factory AnimatorAlias.fromJson(Map<String, dynamic> json) => AnimatorAlias(
    name: json['name'] as String? ?? '',
    states: [
      for (final s in (json['states'] as List?) ?? const [])
        if (s is String) s,
    ],
    all: json['all'] as bool? ?? false,
    x: (json['x'] as num?)?.toDouble() ?? 0,
    y: (json['y'] as num?)?.toDouble() ?? 0,
  );

  /// This alias as JSON: `name`, `states` (or `all`), `x` and `y`.
  Map<String, dynamic> toJson() => {
    'name': name,
    if (all) 'all': true else 'states': states,
    'x': x,
    'y': y,
  };

  /// A copy with the given fields replaced.
  AnimatorAlias copyWith({
    String? name,
    List<String>? states,
    bool? all,
    double? x,
    double? y,
  }) => AnimatorAlias(
    name: name ?? this.name,
    states: states ?? this.states,
    all: all ?? this.all,
    x: x ?? this.x,
    y: y ?? this.y,
  );
}

/// A note on a machine's canvas: a box behind the nodes it groups. Means
/// nothing at runtime. A format 3 feature.
class AnimatorComment {
  /// A box of [text] at ([x], [y]), [width] by [height], in [color]
  /// (`0xAARRGGBB`; null for the editor's own).
  const AnimatorComment({
    this.text = '',
    this.x = 0,
    this.y = 0,
    this.width = 240,
    this.height = 160,
    this.color,
  });

  /// What it says.
  final String text;

  /// Its left edge.
  final double x;

  /// Its top edge.
  final double y;

  /// How wide it is.
  final double width;

  /// How tall it is.
  final double height;

  /// Its colour as `0xAARRGGBB`; null for the editor's own.
  final int? color;

  /// Reads [toJson]'s shape.
  factory AnimatorComment.fromJson(Map<String, dynamic> json) =>
      AnimatorComment(
        text: json['text'] as String? ?? '',
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 240,
        height: (json['height'] as num?)?.toDouble() ?? 160,
        color: finiteInt(json['color'] as num?),
      );

  /// This comment as JSON.
  Map<String, dynamic> toJson() => {
    'text': text,
    'x': x,
    'y': y,
    'width': width,
    'height': height,
    if (color != null) 'color': color,
  };

  /// A copy with the given fields replaced.
  AnimatorComment copyWith({
    String? text,
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
  }) => AnimatorComment(
    text: text ?? this.text,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    color: color ?? this.color,
  );
}

/// Where a path leads in a machine: the machines walked into, from the
/// one it was resolved in (first) to the one holding the node (last), and
/// the node's name and kind there.
class AnimatorPath {
  /// A path through [machines] to [name], a [kind].
  const AnimatorPath(this.machines, this.name, this.kind);

  /// The machines from the one resolved in to the one holding the node.
  final List<AnimatorMachine> machines;

  /// The node's name in its machine.
  final String name;

  /// What the node is.
  final AnimatorNodeKind kind;

  /// The machine holding the node.
  AnimatorMachine get holder => machines.last;
}

/// A state machine: states and the transitions between them, and — format
/// 3 — sub-machines, conduits, aliases, conditional entry and comments. A
/// graph's base layer is one, each extra layer holds one, and each
/// sub-machine is one. Immutable: an editor replaces it.
class AnimatorMachine {
  /// A machine called [name] (empty for a layer's own), drawn at ([x], [y])
  /// in its parent.
  const AnimatorMachine({
    this.name = '',
    this.states = const [],
    this.machines = const [],
    this.conduits = const [],
    this.aliases = const [],
    this.transitions = const [],
    this.entry = '',
    this.entryTransitions = const [],
    this.comments = const [],
    this.x = 0,
    this.y = 0,
  });

  /// What joins a path's names: `Locomotion/run`.
  static const String separator = '/';

  /// What its parent's transitions call it.
  final String name;

  /// Its states.
  final List<AnimatorState> states;

  /// The machines nested in it.
  final List<AnimatorMachine> machines;

  /// Its conduits.
  final List<AnimatorConduit> conduits;

  /// Its aliases.
  final List<AnimatorAlias> aliases;

  /// Its transitions. Their order breaks ties of priority.
  final List<AnimatorTransition> transitions;

  /// The state (or sub-machine, or conduit) it starts in when no entry
  /// transition holds; empty starts in the first state (else the first
  /// sub-machine).
  final String entry;

  /// Where it starts when their conditions hold, tried before [entry].
  final List<AnimatorEntryTransition> entryTransitions;

  /// Notes on its canvas.
  final List<AnimatorComment> comments;

  /// Where its node sits in its parent's canvas.
  final double x;

  /// Where its node sits in its parent's canvas.
  final double y;

  /// Whether it is no more than a format 2 graph could hold: states and
  /// transitions alone.
  bool get isFlat =>
      machines.isEmpty &&
      conduits.isEmpty &&
      aliases.isEmpty &&
      entryTransitions.isEmpty &&
      comments.isEmpty;

  // Lookups worked out once per machine. A machine is not changed once
  // made, but a list changed in place under it is noticed by its length.
  static final Expando<_MachineIndex> _indexes = Expando('AnimatorMachine');

  _MachineIndex get _index {
    final known = _indexes[this];
    if (known != null && known.fits(this)) return known;
    return _indexes[this] = _MachineIndex(this);
  }

  /// The first state of its own called [name], or null.
  AnimatorState? stateNamed(String name) => _index.states[name];

  /// The first sub-machine of its own called [name], or null.
  AnimatorMachine? machineNamed(String name) => _index.machines[name];

  /// The first conduit of its own called [name], or null.
  AnimatorConduit? conduitNamed(String name) => _index.conduits[name];

  /// The first alias of its own called [name], or null.
  AnimatorAlias? aliasNamed(String name) => _index.aliases[name];

  /// What its own node [name] is — states first, then sub-machines,
  /// conduits and aliases, as a name used twice resolves — or null.
  AnimatorNodeKind? kindOf(String name) {
    if (stateNamed(name) != null) return AnimatorNodeKind.state;
    if (machineNamed(name) != null) return AnimatorNodeKind.machine;
    if (conduitNamed(name) != null) return AnimatorNodeKind.conduit;
    if (aliasNamed(name) != null) return AnimatorNodeKind.alias;
    return null;
  }

  /// Every name of its own, in the order kinds resolve: states,
  /// sub-machines, conduits, aliases.
  Iterable<String> get childNames sync* {
    for (final s in states) {
      yield s.name;
    }
    for (final m in machines) {
      yield m.name;
    }
    for (final c in conduits) {
      yield c.name;
    }
    for (final a in aliases) {
      yield a.name;
    }
  }

  /// Where [path] leads from here: a name of its own, or names joined by
  /// [separator] through sub-machines. A name that itself holds the
  /// separator (allowed before format 3) is found first as a whole. Null
  /// when it leads nowhere; empty is null too.
  AnimatorPath? resolve(String path) => _resolve(path, [this], 0);

  static AnimatorPath? _resolve(
    String path,
    List<AnimatorMachine> chain,
    int depth,
  ) {
    if (path.isEmpty || depth > _maxDepth) return null;
    final here = chain.last;
    final kind = here.kindOf(path);
    if (kind != null) return AnimatorPath(List.unmodifiable(chain), path, kind);
    var cut = path.indexOf(separator);
    while (cut > 0) {
      final head = path.substring(0, cut);
      final inner = here.machineNamed(head);
      if (inner != null) {
        final found = _resolve(path.substring(cut + 1), [
          ...chain,
          inner,
        ], depth + 1);
        if (found != null) return found;
      }
      cut = path.indexOf(separator, cut + 1);
    }
    return null;
  }

  /// Machines nested deeper than this are not looked into.
  static const int _maxDepth = 32;

  /// The state at [path], or null.
  AnimatorState? stateAt(String path) {
    final p = resolve(path);
    return p?.kind == AnimatorNodeKind.state
        ? p!.holder.stateNamed(p.name)
        : null;
  }

  /// The machine at [path] — this one for an empty path — or null.
  AnimatorMachine? machineAt(String path) {
    if (path.isEmpty) return this;
    final p = resolve(path);
    return p?.kind == AnimatorNodeKind.machine
        ? p!.holder.machineNamed(p.name)
        : null;
  }

  /// Its transitions from its own node [name] (a state, sub-machine,
  /// conduit or alias), in the order they are tried: the highest priority
  /// first and, among equals, the one listed first. Muted ones are left
  /// out, and while any is solo, all but the solo ones. Worked out once
  /// per name.
  List<AnimatorTransition> transitionsFrom(String name) =>
      _index.from.putIfAbsent(name, () => _ordered((t) => t.from == name));

  /// Its Any State transitions, in the order [transitionsFrom] tries them.
  List<AnimatorTransition> get anyTransitions =>
      transitionsFrom(AnimatorTransition.anyState);

  List<AnimatorTransition> _ordered(bool Function(AnimatorTransition) keep) {
    final picked = [
      for (var i = 0; i < transitions.length; i++)
        if (keep(transitions[i]) && !transitions[i].mute) i,
    ];
    final solo = picked.any((i) => transitions[i].solo);
    final order =
        [
          for (final i in picked)
            if (!solo || transitions[i].solo) i,
        ]..sort((a, b) {
          final byPriority = transitions[b].priority.compareTo(
            transitions[a].priority,
          );
          return byPriority != 0 ? byPriority : a - b;
        });
    return List.unmodifiable([for (final i in order) transitions[i]]);
  }

  /// Its aliases that cover the state at [path] (from here).
  List<AnimatorAlias> aliasesCovering(String path) => [
    for (final a in aliases)
      if (a.covers(path)) a,
  ];

  /// Its entry transitions, highest priority first (ties in listed
  /// order).
  List<AnimatorEntryTransition> get entryOrder => _index.entry ??= () {
    final order = List<int>.generate(entryTransitions.length, (i) => i)
      ..sort((a, b) {
        final byPriority = entryTransitions[b].priority.compareTo(
          entryTransitions[a].priority,
        );
        return byPriority != 0 ? byPriority : a - b;
      });
    return List<AnimatorEntryTransition>.unmodifiable([
      for (final i in order) entryTransitions[i],
    ]);
  }();

  /// The node it starts in when no entry transition holds: [entry] when
  /// it names one of its own nodes, else its first state, else its first
  /// sub-machine; empty when it has neither.
  String get entryName {
    if (entry.isNotEmpty && resolve(entry) != null) return entry;
    if (states.isNotEmpty) return states.first.name;
    if (machines.isNotEmpty) return machines.first.name;
    return '';
  }

  /// Every state in it, its sub-machines' included, with its path from
  /// here.
  Iterable<({String path, AnimatorState state})> get allStates sync* {
    yield* _allStates('', 0);
  }

  Iterable<({String path, AnimatorState state})> _allStates(
    String prefix,
    int depth,
  ) sync* {
    for (final s in states) {
      yield (path: '$prefix${s.name}', state: s);
    }
    if (depth >= _maxDepth) return;
    for (final m in machines) {
      yield* m._allStates('$prefix${m.name}$separator', depth + 1);
    }
  }

  /// The format version it needs: what its states and transitions need,
  /// and 3 with anything a flat format 2 machine can't hold.
  int get neededVersion {
    var v = isFlat ? 1 : 3;
    for (final s in states) {
      if (s.neededVersion > v) v = s.neededVersion;
    }
    for (final t in transitions) {
      if (t.neededVersion > v) v = t.neededVersion;
    }
    return v;
  }

  /// Every parameter it reads or writes: its states', its transitions' and
  /// entry transitions' conditions, its sub-machines'.
  Set<String> get parameters => {
    for (final s in states) ...s.parameters,
    for (final t in transitions)
      for (final c in t.conditions) c.parameter,
    for (final t in entryTransitions)
      for (final c in t.conditions) c.parameter,
    for (final m in machines) ...m.parameters,
  };

  /// Every clip its states can play, its sub-machines' included.
  Set<String> get clips => {for (final s in allStates) ...s.state.clips};

  /// Every clip it can play as its states play them, mirrored where they
  /// say ([AnimatorState.playedClips]).
  Set<String> get playedClips => {
    for (final s in allStates) ...s.state.playedClips,
  };

  /// A copy with [rename] applied to every parameter it reads or writes,
  /// all the way down.
  AnimatorMachine renameParameters(String Function(String) rename) {
    List<AnimatorCondition> conditions(List<AnimatorCondition> cs) => [
      for (final c in cs)
        AnimatorCondition(
          parameter: rename(c.parameter),
          op: c.op,
          value: c.value,
        ),
    ];
    return copyWith(
      states: [for (final s in states) s.renameParameters(rename)],
      transitions: [
        for (final t in transitions)
          t.copyWith(conditions: conditions(t.conditions)),
      ],
      entryTransitions: [
        for (final t in entryTransitions)
          t.copyWith(conditions: conditions(t.conditions)),
      ],
      machines: [for (final m in machines) m.renameParameters(rename)],
    );
  }

  /// A copy playing the clips [map] gives, all the way down.
  AnimatorMachine mapClips(String Function(String clip) map) => copyWith(
    states: [for (final s in states) s.mapClips(map)],
    machines: [for (final m in machines) m.mapClips(map)],
  );

  /// A copy with its own node [from] renamed [to], and every name and
  /// path of its own that led there leading there still: transitions,
  /// entry, entry transitions and aliases. Nodes of other kinds, and a
  /// sub-machine's insides, are left as they were.
  AnimatorMachine renameChild(String from, String to) {
    final kind = kindOf(from);
    if (kind == null || from == to) return this;
    final fix = _pathFixer(from, to);
    return copyWith(
      states: [
        for (final s in states)
          kind == AnimatorNodeKind.state && s.name == from
              ? s.copyWith(name: to)
              : s,
      ],
      machines: [
        for (final m in machines)
          kind == AnimatorNodeKind.machine && m.name == from
              ? m.copyWith(name: to)
              : m,
      ],
      conduits: [
        for (final c in conduits)
          kind == AnimatorNodeKind.conduit && c.name == from
              ? c.copyWith(name: to)
              : c,
      ],
      aliases: [
        for (final a in aliases)
          (kind == AnimatorNodeKind.alias && a.name == from
                  ? a.copyWith(name: to)
                  : a)
              .copyWith(states: [for (final s in a.states) fix(s)]),
      ],
      transitions: [
        for (final t in transitions)
          t.copyWith(from: t.from == from ? to : t.from, to: fix(t.to)),
      ],
      entry: fix(entry),
      entryTransitions: [
        for (final t in entryTransitions) t.copyWith(to: fix(t.to)),
      ],
    );
  }

  /// What a reference becomes when the node at [from] (a path from the
  /// machine the reference is in) is renamed, its last name becoming [to].
  static String Function(String) _pathFixer(String from, String to) {
    final cut = from.lastIndexOf(separator);
    final now = cut < 0 ? to : '${from.substring(0, cut + 1)}$to';
    return (ref) {
      if (ref == from) return now;
      if (ref.startsWith('$from$separator')) {
        return '$now${ref.substring(from.length)}';
      }
      return ref;
    };
  }

  /// A copy with the node [from] renamed [to] in the machine at [machine]
  /// (a path from here; empty for this one), and every path leading into
  /// it from here or from a machine between fixed to match.
  AnimatorMachine renameAt(String machine, String from, String to) {
    if (machine.isEmpty) return renameChild(from, to);
    final p = resolve(machine);
    if (p == null || p.kind != AnimatorNodeKind.machine) return this;
    return _renameDown(machine, from, to);
  }

  AnimatorMachine _renameDown(String machine, String from, String to) {
    final p = resolve(machine)!;
    // The first machine on the way, and the rest of the way from it.
    final first = p.machines.length > 1 ? p.machines[1] : null;
    final child = first ?? machineNamed(p.name)!;
    final rest = first == null ? '' : machine.substring(child.name.length + 1);
    final renamedInside = rest.isEmpty
        ? child.renameChild(from, to)
        : child._renameDown(rest, from, to);
    final fix = _pathFixer('$machine$separator$from', to);
    return copyWith(
      machines: [
        for (final m in machines) identical(m, child) ? renamedInside : m,
      ],
      aliases: [
        for (final a in aliases)
          a.copyWith(states: [for (final s in a.states) fix(s)]),
      ],
      transitions: [for (final t in transitions) t.copyWith(to: fix(t.to))],
      entry: fix(entry),
      entryTransitions: [
        for (final t in entryTransitions) t.copyWith(to: fix(t.to)),
      ],
    );
  }

  /// A copy with the machine at [path] (empty for this one) replaced by
  /// what [update] makes of it; this one when the path leads to no
  /// machine.
  AnimatorMachine updateAt(
    String path,
    AnimatorMachine Function(AnimatorMachine machine) update,
  ) {
    if (path.isEmpty) return update(this);
    final p = resolve(path);
    if (p == null || p.kind != AnimatorNodeKind.machine) return this;
    final child = p.machines.length > 1 ? p.machines[1] : machineNamed(p.name)!;
    final rest = p.machines.length > 1
        ? path.substring(child.name.length + 1)
        : '';
    final updated = child.updateAt(rest, update);
    return copyWith(
      machines: [for (final m in machines) identical(m, child) ? updated : m],
    );
  }

  /// What is wrong with it, in words an author can act on: names, entry,
  /// transitions that lead nowhere or test missing parameters, aliases,
  /// conduits, and its states' blend trees, parameters, events and
  /// drivers; its sub-machines' too. [parameter] looks a parameter's type
  /// up (null when the graph has none of that name). [where] names this
  /// machine in the messages (its path, empty for a layer's own).
  List<String> validate(
    AnimatorParameterType? Function(String name) parameter, {
    String where = '',
  }) {
    final problems = <String>[];
    _validate(problems, parameter, where, 0);
    return problems;
  }

  void _validate(
    List<String> problems,
    AnimatorParameterType? Function(String name) parameter,
    String where,
    int depth,
  ) {
    // "In "Locomotion", a transition…" in a sub-machine; "A transition…" in
    // a layer's own machine, as format 2 said it.
    String sentence(String rest) => where.isEmpty
        ? '${rest[0].toUpperCase()}${rest.substring(1)}'
        : 'In "$where", $rest';
    String stateName(String name) => where.isEmpty ? name : '$where/$name';
    final seen = <String>{};
    for (final s in states) {
      if (s.name.isEmpty) {
        problems.add(sentence('a state has no name.'));
      } else if (!seen.add(s.name)) {
        problems.add(sentence('two states are named "${s.name}".'));
      }
      _validateState(problems, s, stateName(s.name), parameter);
    }
    for (final name in [
      for (final m in machines) m.name,
      for (final c in conduits) c.name,
      for (final a in aliases) a.name,
    ]) {
      if (name.isEmpty) {
        problems.add(sentence('a node has no name.'));
      } else if (!seen.add(name)) {
        problems.add(sentence('two nodes are named "$name".'));
      }
    }
    if (entry.isNotEmpty && resolve(entry) == null) {
      problems.add('The entry state "${stateName(entry)}" does not exist.');
    }
    for (final t in entryTransitions) {
      if (resolve(t.to) == null) {
        problems.add(
          sentence(
            'an entry transition goes to "${t.to}", which does not exist.',
          ),
        );
      }
      for (final c in t.conditions) {
        if (parameter(c.parameter) == null) {
          problems.add(
            sentence(
              'an entry transition tests "${c.parameter}", which is not a '
              'parameter.',
            ),
          );
        }
      }
    }
    for (final a in aliases) {
      for (final s in a.states) {
        final p = resolve(s);
        if (p == null ||
            (p.kind != AnimatorNodeKind.state &&
                p.kind != AnimatorNodeKind.machine)) {
          problems.add(
            sentence(
              'alias "${a.name}" stands for "$s", which is not a state.',
            ),
          );
        }
      }
    }
    for (final c in conduits) {
      if (transitionsFrom(c.name).isEmpty) {
        problems.add(
          sentence(
            'conduit "${c.name}" has no way out, so nothing passes '
            'through it.',
          ),
        );
      }
    }
    final inMachine = where.isEmpty ? '' : 'In "$where", ';
    for (final t in transitions) {
      final label = '$inMachine${t.from} → ${t.toExit ? 'Exit' : t.to}';
      final fromKind = t.isFromAny ? null : kindOf(t.from);
      if (!t.isFromAny && fromKind == null) {
        problems.add(
          sentence('a transition leaves "${t.from}", which does not exist.'),
        );
      }
      if (!t.toExit) {
        final to = resolve(t.to);
        if (to == null ||
            to.kind == AnimatorNodeKind.alias ||
            (to.kind == AnimatorNodeKind.conduit && to.machines.length > 1)) {
          problems.add(
            sentence('a transition goes to "${t.to}", which does not exist.'),
          );
        }
      }
      if (t.conditions.isEmpty &&
          !t.hasExitTime &&
          fromKind != AnimatorNodeKind.conduit &&
          fromKind != AnimatorNodeKind.machine) {
        problems.add(
          '$label has no conditions and no exit time, so it fires at once.',
        );
      }
      for (final c in t.conditions) {
        if (parameter(c.parameter) == null) {
          problems.add(
            '$label tests "${c.parameter}", which is not a parameter.',
          );
        }
      }
      if (t.duration < 0) problems.add('$label has a negative duration.');
      if (t.offset < 0 || t.offset > 1) {
        problems.add('$label starts its state at ${t.offset}, outside 0–1.');
      }
    }
    if (depth >= _maxDepth) {
      problems.add(sentence('machines are nested too deep.'));
      return;
    }
    for (final m in machines) {
      if (m.name.contains(separator)) {
        problems.add(
          sentence(
            'machine "${m.name}" has "$separator" in its name, which paths '
            'use.',
          ),
        );
      }
      m._validate(problems, parameter, stateName(m.name), depth + 1);
    }
  }

  static void _validateState(
    List<String> problems,
    AnimatorState s,
    String name,
    AnimatorParameterType? Function(String name) parameter,
  ) {
    bool isNumber(AnimatorParameterType? t) =>
        t == AnimatorParameterType.float || t == AnimatorParameterType.int;
    void number(String what, String param) {
      final type = parameter(param);
      if (type == null) {
        problems.add('State "$name" $what "$param", which is not a parameter.');
      } else if (!isNumber(type)) {
        problems.add('State "$name" $what "$param", which is not a number.');
      }
    }

    final tree = s.blend;
    if (tree != null) {
      // The tree's own axes as format 2 checked them — an empty one too —
      // then whatever its nested trees and direct motions read.
      final checked = <String>{};
      if (tree.mode != AnimatorBlendMode.direct) {
        for (final p in [tree.parameter, if (tree.isTwoD) tree.parameterY]) {
          if (checked.add(p)) number('blends by', p);
        }
      }
      for (final p in tree.parameters) {
        if (checked.add(p)) number('blends by', p);
      }
      if (tree.motions.isEmpty) {
        problems.add('State "$name" has a blend tree with no motions.');
      }
      if (tree.motions.any((m) => m.tree == null && m.clip.isEmpty)) {
        problems.add('State "$name" has a blend motion with no clip.');
      }
      if (tree.mode == AnimatorBlendMode.direct &&
          tree.motions.any((m) => m.parameter.isEmpty)) {
        problems.add(
          'State "$name" has a direct blend motion with no parameter.',
        );
      }
    }
    if (s.speedParam.isNotEmpty) number('scales its speed by', s.speedParam);
    if (s.cycleOffsetParam.isNotEmpty) number('starts at', s.cycleOffsetParam);
    for (final w in s.windows) {
      if (w.to <= w.from) {
        problems.add(
          'State "$name" has a window "${w.name}" that never opens.',
        );
      }
    }
    for (final e in s.events) {
      if (e.at < 0 || e.at > 1) {
        problems.add(
          'State "$name" sends "${e.name}" at ${e.at}, outside its clip (0–1).',
        );
      }
    }
    for (final d in s.drivers) {
      if (parameter(d.parameter) == null) {
        problems.add(
          'State "$name" drives "${d.parameter}", which is not a parameter.',
        );
      }
      if (d.op == AnimatorDriverOp.copy && parameter(d.source) == null) {
        problems.add(
          'State "$name" copies "${d.source}", which is not a parameter.',
        );
      }
    }
    for (final b in s.behaviours) {
      if (b.id.trim().isEmpty) {
        problems.add('State "$name" runs a behaviour with no id.');
      }
    }
  }

  /// Reads a machine's contents from [json] — the keys [contentsToJson]
  /// writes, in a graph, a layer or a sub-machine — with [name], [x] and
  /// [y] from the same map when it has them. Missing lists are empty and
  /// entries that are not maps are skipped.
  factory AnimatorMachine.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) read) => [
      for (final e in (json[key] as List?) ?? const [])
        if (e is Map) read(e.cast<String, dynamic>()),
    ];
    return AnimatorMachine(
      name: json['name'] as String? ?? '',
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
      entry: json['entry'] as String? ?? '',
      states: list('states', AnimatorState.fromJson),
      transitions: list('transitions', AnimatorTransition.fromJson),
      entryTransitions: list(
        'entryTransitions',
        AnimatorEntryTransition.fromJson,
      ),
      machines: list('machines', AnimatorMachine.fromJson),
      conduits: list('conduits', AnimatorConduit.fromJson),
      aliases: list('aliases', AnimatorAlias.fromJson),
      comments: list('comments', AnimatorComment.fromJson),
    );
  }

  /// Its contents as JSON, without its name or place: `entry`, `states`
  /// and `transitions` always, the rest only when it has any.
  Map<String, dynamic> contentsToJson() => {
    'entry': entry,
    'states': [for (final s in states) s.toJson()],
    'transitions': [for (final t in transitions) t.toJson()],
    if (entryTransitions.isNotEmpty)
      'entryTransitions': [for (final t in entryTransitions) t.toJson()],
    if (machines.isNotEmpty) 'machines': [for (final m in machines) m.toJson()],
    if (conduits.isNotEmpty) 'conduits': [for (final c in conduits) c.toJson()],
    if (aliases.isNotEmpty) 'aliases': [for (final a in aliases) a.toJson()],
    if (comments.isNotEmpty) 'comments': [for (final c in comments) c.toJson()],
  };

  /// This machine as a sub-machine's JSON: `name`, `x`, `y` and its
  /// contents.
  Map<String, dynamic> toJson() => {
    'name': name,
    'x': x,
    'y': y,
    ...contentsToJson(),
  };

  /// A copy with the given fields replaced; the lists are shared, not
  /// copied.
  AnimatorMachine copyWith({
    String? name,
    List<AnimatorState>? states,
    List<AnimatorMachine>? machines,
    List<AnimatorConduit>? conduits,
    List<AnimatorAlias>? aliases,
    List<AnimatorTransition>? transitions,
    String? entry,
    List<AnimatorEntryTransition>? entryTransitions,
    List<AnimatorComment>? comments,
    double? x,
    double? y,
  }) => AnimatorMachine(
    name: name ?? this.name,
    states: states ?? this.states,
    machines: machines ?? this.machines,
    conduits: conduits ?? this.conduits,
    aliases: aliases ?? this.aliases,
    transitions: transitions ?? this.transitions,
    entry: entry ?? this.entry,
    entryTransitions: entryTransitions ?? this.entryTransitions,
    comments: comments ?? this.comments,
    x: x ?? this.x,
    y: y ?? this.y,
  );
}

/// A machine's lookups by name, and the order its transitions are tried
/// in.
class _MachineIndex {
  _MachineIndex(AnimatorMachine m)
    : _states = m.states.length,
      _machines = m.machines.length,
      _conduits = m.conduits.length,
      _aliases = m.aliases.length,
      _transitions = m.transitions.length,
      _entry = m.entryTransitions.length {
    for (final s in m.states) {
      states.putIfAbsent(s.name, () => s);
    }
    for (final c in m.machines) {
      machines.putIfAbsent(c.name, () => c);
    }
    for (final c in m.conduits) {
      conduits.putIfAbsent(c.name, () => c);
    }
    for (final a in m.aliases) {
      aliases.putIfAbsent(a.name, () => a);
    }
  }

  final int _states, _machines, _conduits, _aliases, _transitions, _entry;
  final Map<String, AnimatorState> states = {};
  final Map<String, AnimatorMachine> machines = {};
  final Map<String, AnimatorConduit> conduits = {};
  final Map<String, AnimatorAlias> aliases = {};
  final Map<String, List<AnimatorTransition>> from = {};
  List<AnimatorEntryTransition>? entry;

  bool fits(AnimatorMachine m) =>
      m.states.length == _states &&
      m.machines.length == _machines &&
      m.conduits.length == _conduits &&
      m.aliases.length == _aliases &&
      m.transitions.length == _transitions &&
      m.entryTransitions.length == _entry;
}
