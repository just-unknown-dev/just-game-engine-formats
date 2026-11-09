// Animator graph format 3: layers, sub-machines, conduits, aliases, entry
// transitions and comments, and the new fields of states and transitions
// — each written only when used, so older graphs keep their version and
// their bytes; paths through sub-machines; renames that follow them; and
// override sets.
import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

const _speed = AnimatorParameter(name: 'speed');
const _grounded = AnimatorParameter(
  name: 'grounded',
  type: AnimatorParameterType.bool,
);
const _attack = AnimatorParameter(
  name: 'attack',
  type: AnimatorParameterType.trigger,
);

AnimatorCondition _when(String p, [AnimatorOp op = AnimatorOp.equals]) =>
    AnimatorCondition(parameter: p, op: op, value: op == AnimatorOp.equals);

/// A base layer with a Locomotion sub-machine (idle, run) and an Air state,
/// a conduit choosing between them, and an alias over Locomotion.
const _nested = AnimatorGraph(
  parameters: [_speed, _grounded, _attack],
  entry: 'Locomotion',
  machines: [
    AnimatorMachine(
      name: 'Locomotion',
      entry: 'idle',
      states: [
        AnimatorState(name: 'idle'),
        AnimatorState(name: 'run'),
      ],
      transitions: [
        AnimatorTransition(
          from: 'idle',
          to: 'run',
          conditions: [
            AnimatorCondition(
              parameter: 'speed',
              op: AnimatorOp.greater,
              value: 1,
            ),
          ],
        ),
        AnimatorTransition(
          from: 'run',
          toExit: true,
          conditions: [AnimatorCondition(parameter: 'grounded', value: false)],
        ),
      ],
    ),
  ],
  states: [
    AnimatorState(name: 'air', empty: false, tags: ['airborne']),
  ],
  conduits: [AnimatorConduit(name: 'landing')],
  aliases: [
    AnimatorAlias(name: 'onGround', states: ['Locomotion']),
  ],
  transitions: [
    AnimatorTransition(from: 'Locomotion', to: 'air'),
    AnimatorTransition(
      from: 'air',
      to: 'landing',
      conditions: [AnimatorCondition(parameter: 'grounded')],
    ),
    AnimatorTransition(
      from: 'landing',
      to: 'Locomotion/run',
      conditions: [
        AnimatorCondition(parameter: 'speed', op: AnimatorOp.greater, value: 1),
      ],
    ),
    AnimatorTransition(from: 'landing', to: 'Locomotion'),
    AnimatorTransition(
      from: 'onGround',
      to: 'air',
      conditions: [AnimatorCondition(parameter: 'attack')],
    ),
  ],
);

void main() {
  group('versions', () {
    test('format 1 and 2 graphs keep their version and their bytes', () {
      const v1 = AnimatorGraph(
        parameters: [_speed],
        states: [
          AnimatorState(name: 'idle'),
          AnimatorState(name: 'run'),
        ],
        transitions: [
          AnimatorTransition(
            from: 'idle',
            to: 'run',
            conditions: [
              AnimatorCondition(
                parameter: 'speed',
                op: AnimatorOp.greater,
                value: 1,
              ),
            ],
          ),
        ],
      );
      final v2 = v1.copyWith(
        transitions: [v1.transitions.single.copyWith(duration: 0.2)],
      );
      for (final (graph, version) in [(v1, 1), (v2, 2)]) {
        final text = graph.encode();
        expect(jsonDecode(text)['version'], version);
        expect(AnimatorGraph.parse(text).encode(), text);
        expect(jsonDecode(text), isNot(contains('layers')));
      }
    });

    test('each format 3 feature makes it version 3, and reads back', () {
      const flat = AnimatorGraph(
        parameters: [_speed, _grounded],
        states: [AnimatorState(name: 'idle')],
      );
      final features = <String, AnimatorGraph>{
        'a layer': flat.copyWith(
          layers: [const AnimatorLayer(name: 'Upper', weight: 0.5)],
        ),
        'a sub-machine': flat.copyWith(
          machines: [const AnimatorMachine(name: 'Air')],
        ),
        'a conduit': flat.copyWith(
          conduits: [const AnimatorConduit(name: 'c')],
        ),
        'an alias': flat.copyWith(
          aliases: [const AnimatorAlias(name: 'a', all: true)],
        ),
        'an entry transition': flat.copyWith(
          entryTransitions: [
            AnimatorEntryTransition(
              to: 'idle',
              conditions: [_when('grounded')],
            ),
          ],
        ),
        'a comment': flat.copyWith(
          comments: [const AnimatorComment(text: 'legs')],
        ),
        'an empty state': flat.copyWith(
          states: [const AnimatorState(name: 'idle', empty: true)],
        ),
        'a speed parameter': flat.copyWith(
          states: [const AnimatorState(name: 'idle', speedParam: 'speed')],
        ),
        'tags': flat.copyWith(
          states: [
            const AnimatorState(name: 'idle', tags: ['calm']),
          ],
        ),
        'an event': flat.copyWith(
          states: [
            const AnimatorState(
              name: 'idle',
              events: [AnimatorEvent(name: 'step', at: 0.5)],
            ),
          ],
        ),
        'a window': flat.copyWith(
          states: [
            const AnimatorState(
              name: 'idle',
              windows: [AnimatorWindow(name: 'hit', from: 0.3, to: 0.5)],
            ),
          ],
        ),
        'a driver': flat.copyWith(
          states: [
            const AnimatorState(
              name: 'idle',
              drivers: [AnimatorDriver(parameter: 'speed', value: 2)],
            ),
          ],
        ),
        'a transition offset': flat.copyWith(
          transitions: [
            const AnimatorTransition(
              from: 'idle',
              to: 'idle',
              hasExitTime: true,
              offset: 0.25,
            ),
          ],
        ),
        'an interruption setting': flat.copyWith(
          transitions: [
            const AnimatorTransition(
              from: 'idle',
              to: 'idle',
              hasExitTime: true,
              interruption: AnimatorInterruption.nextThenCurrent,
            ),
          ],
        ),
        'a blend mode': flat.copyWith(
          states: [
            const AnimatorState(
              name: 'idle',
              blend: AnimatorBlendTree(
                type: AnimatorBlendType.twoD,
                mode: AnimatorBlendMode.freeformCartesian,
                parameter: 'speed',
                parameterY: 'speed',
                motions: [AnimatorBlendMotion(clip: 'a')],
              ),
            ),
          ],
        ),
        'a nested tree': flat.copyWith(
          states: [
            const AnimatorState(
              name: 'idle',
              blend: AnimatorBlendTree(
                parameter: 'speed',
                motions: [
                  AnimatorBlendMotion(
                    tree: AnimatorBlendTree(
                      parameter: 'speed',
                      motions: [AnimatorBlendMotion(clip: 'walk')],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      };
      for (final MapEntry(key: what, value: graph) in features.entries) {
        expect(graph.neededVersion, 3, reason: what);
        final text = graph.encode();
        expect(jsonDecode(text)['version'], 3, reason: what);
        final again = AnimatorGraph.parse(text);
        expect(again.encode(), text, reason: '$what reads back the same');
      }
    });

    test('the whole nested graph round-trips through its JSON form', () {
      final text = _nested.encode();
      final again = AnimatorGraph.parse(text);
      expect(again.encode(), text);
      expect(again.machines.single.states.map((s) => s.name), ['idle', 'run']);
      expect(again.machines.single.transitions.last.toExit, isTrue);
      expect(again.conduits.single.name, 'landing');
      expect(again.aliases.single.states, ['Locomotion']);
      expect(again.states.single.tags, ['airborne']);
    });

    test('a layer holds its machine in its own map', () {
      const graph = AnimatorGraph(
        parameters: [_attack],
        states: [AnimatorState(name: 'idle')],
        layers: [
          AnimatorLayer(
            name: 'Upper',
            weight: 0.75,
            blending: AnimatorLayerBlending.additive,
            mask: AnimatorMask(bones: ['spine', 'neck']),
            machine: AnimatorMachine(
              entry: 'none',
              states: [
                AnimatorState(name: 'none', empty: true),
                AnimatorState(name: 'strike'),
              ],
              transitions: [
                AnimatorTransition(
                  from: '*',
                  to: 'strike',
                  conditions: [AnimatorCondition(parameter: 'attack')],
                ),
              ],
            ),
          ),
        ],
      );
      final json = jsonDecode(graph.encode()) as Map<String, dynamic>;
      final layer = (json['layers'] as List).single as Map<String, dynamic>;
      expect(layer['name'], 'Upper');
      expect(layer['blending'], 'additive');
      expect(layer['mask'], {
        'bones': ['spine', 'neck'],
      });
      expect(layer['entry'], 'none');
      expect((layer['states'] as List).first, {
        'name': 'none',
        'empty': true,
        'x': 0.0,
        'y': 0.0,
      });
      final again = AnimatorGraph.fromJson(json);
      expect(again.layers.single.machine.stateNamed('strike'), isNotNull);
      expect(again.allLayers.map((l) => l.name), [
        AnimatorGraph.baseLayerName,
        'Upper',
      ]);
      expect(again.validate(), isEmpty);
    });

    test('a graph from a newer engine is refused', () {
      expect(
        () => AnimatorGraph.fromJson({
          'version': AnimatorGraph.formatVersion + 1,
        }),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
    });
  });

  group('machines', () {
    final base = _nested.base;

    test('a path leads through sub-machines; a name holding "/" is found '
        'whole first', () {
      expect(base.stateAt('Locomotion/run')?.name, 'run');
      expect(base.machineAt('Locomotion')?.name, 'Locomotion');
      expect(base.machineAt(''), same(base));
      expect(base.stateAt('Locomotion/nowhere'), isNull);
      expect(base.resolve('landing')?.kind, AnimatorNodeKind.conduit);
      expect(base.resolve('onGround')?.kind, AnimatorNodeKind.alias);

      const legacy = AnimatorMachine(
        states: [AnimatorState(name: 'a/b')],
        machines: [
          AnimatorMachine(
            name: 'a',
            states: [AnimatorState(name: 'b')],
          ),
        ],
      );
      final whole = legacy.resolve('a/b')!;
      expect(whole.machines, hasLength(1), reason: 'the state named "a/b"');
      expect(whole.kind, AnimatorNodeKind.state);
    });

    test('every state, with its path', () {
      expect(base.allStates.map((s) => s.path), [
        'air',
        'Locomotion/idle',
        'Locomotion/run',
      ]);
      expect(_nested.clips, {'air', 'idle', 'run'});
    });

    test('transitions are tried by priority, then as listed; muted ones '
        'never, and while one is solo only the solo ones', () {
      const m = AnimatorMachine(
        states: [AnimatorState(name: 'a')],
        transitions: [
          AnimatorTransition(from: 'a', to: 'x'),
          AnimatorTransition(from: 'a', to: 'y', priority: 2),
          AnimatorTransition(from: 'a', to: 'z', mute: true, priority: 9),
        ],
      );
      expect(m.transitionsFrom('a').map((t) => t.to), ['y', 'x']);
      final solo = m.copyWith(
        transitions: [
          ...m.transitions,
          const AnimatorTransition(from: 'a', to: 's', solo: true),
        ],
      );
      expect(solo.transitionsFrom('a').map((t) => t.to), ['s']);
    });

    test('entry: entry transitions by priority, then the entry, then the '
        'first state', () {
      const m = AnimatorMachine(
        states: [
          AnimatorState(name: 'a'),
          AnimatorState(name: 'b'),
        ],
        entryTransitions: [
          AnimatorEntryTransition(to: 'a'),
          AnimatorEntryTransition(to: 'b', priority: 1),
        ],
      );
      expect(m.entryOrder.map((t) => t.to), ['b', 'a']);
      expect(m.entryName, 'a');
      expect(m.copyWith(entry: 'b').entryName, 'b');
      expect(m.copyWith(entry: 'gone').entryName, 'a');
      expect(
        const AnimatorMachine(machines: [AnimatorMachine(name: 'm')]).entryName,
        'm',
      );
    });

    test('an alias covers what it names, sub-machines whole', () {
      final alias = base.aliasNamed('onGround')!;
      expect(alias.covers('Locomotion/run'), isTrue);
      expect(alias.covers('air'), isFalse);
      expect(base.aliasesCovering('Locomotion/idle'), [alias]);
      expect(const AnimatorAlias(name: 'a', all: true).covers('x'), isTrue);
    });
  });

  group('renames', () {
    test('a state inside a sub-machine: its own transitions and the paths '
        'that lead to it from above', () {
      final g = _nested.renameNode('run', 'sprint', machine: 'Locomotion');
      final loco = g.machines.single;
      expect(loco.states.map((s) => s.name), ['idle', 'sprint']);
      expect(loco.transitions.first.to, 'sprint');
      expect(loco.transitions.last.from, 'sprint');
      expect(g.transitions[2].to, 'Locomotion/sprint');
      expect(g.validate(), isEmpty);
    });

    test('a sub-machine: transitions, entry, aliases and paths', () {
      final g = _nested.renameNode('Locomotion', 'Ground');
      expect(g.machines.single.name, 'Ground');
      expect(g.entry, 'Ground');
      expect(g.transitions.first.from, 'Ground');
      expect(g.transitions[2].to, 'Ground/run');
      expect(g.transitions[3].to, 'Ground');
      expect(g.aliases.single.states, ['Ground']);
      expect(g.validate(), isEmpty);
    });

    test('a parameter, everywhere it is read or written', () {
      const graph = AnimatorGraph(
        parameters: [
          _speed,
          AnimatorParameter(name: 'other'),
        ],
        states: [
          AnimatorState(
            name: 'move',
            speedParam: 'speed',
            cycleOffsetParam: 'speed',
            drivers: [
              AnimatorDriver(
                parameter: 'other',
                op: AnimatorDriverOp.copy,
                source: 'speed',
              ),
            ],
            blend: AnimatorBlendTree(
              parameter: 'speed',
              motions: [
                AnimatorBlendMotion(
                  tree: AnimatorBlendTree(
                    mode: AnimatorBlendMode.direct,
                    motions: [
                      AnimatorBlendMotion(clip: 'a', parameter: 'speed'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        layers: [
          AnimatorLayer(
            name: 'Upper',
            weightParam: 'speed',
            machine: AnimatorMachine(
              states: [AnimatorState(name: 'x')],
              entryTransitions: [
                AnimatorEntryTransition(
                  to: 'x',
                  conditions: [
                    AnimatorCondition(
                      parameter: 'speed',
                      op: AnimatorOp.greater,
                      value: 0,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
      final g = graph.renameParameter('speed', 'pace');
      expect(g.parameters.first.name, 'pace');
      expect(g.usedParameters, {'pace', 'other'});
      final move = g.states.single;
      expect(move.speedParam, 'pace');
      expect(move.cycleOffsetParam, 'pace');
      expect(move.drivers.single.source, 'pace');
      expect(move.blend!.parameter, 'pace');
      expect(move.blend!.motions.single.tree!.motions.single.parameter, 'pace');
      expect(g.layers.single.weightParam, 'pace');
      expect(
        g
            .layers
            .single
            .machine
            .entryTransitions
            .single
            .conditions
            .single
            .parameter,
        'pace',
      );
      expect(g.validate(), isEmpty);
    });
  });

  group('validate', () {
    test('finds format 3 problems, naming the machine and the layer', () {
      const graph = AnimatorGraph(
        parameters: [_grounded],
        states: [
          AnimatorState(name: 'a', timeline: 't.timeline.json'),
          AnimatorState(
            name: 'b',
            speedParam: 'grounded',
            windows: [AnimatorWindow(name: 'w', from: 0.5, to: 0.5)],
            events: [AnimatorEvent(name: 'e', at: 2)],
            drivers: [AnimatorDriver(parameter: 'gone')],
          ),
        ],
        conduits: [AnimatorConduit(name: 'c')],
        aliases: [
          AnimatorAlias(name: 'al', states: ['nobody']),
        ],
        machines: [
          AnimatorMachine(
            name: 'M',
            states: [AnimatorState(name: 'x')],
            transitions: [AnimatorTransition(from: 'x', to: 'y')],
          ),
        ],
        layers: [
          AnimatorLayer(
            name: 'Upper',
            weight: 2,
            machine: AnimatorMachine(
              states: [AnimatorState(name: 'u', timeline: 'u.timeline.json')],
              entry: 'nope',
            ),
          ),
        ],
      );
      expect(graph.validate(), [
        'State "b" scales its speed by "grounded", which is not a number.',
        'State "b" has a window "w" that never opens.',
        'State "b" sends "e" at 2.0, outside its clip (0–1).',
        'State "b" drives "gone", which is not a parameter.',
        'Alias "al" stands for "nobody", which is not a state.',
        'Conduit "c" has no way out, so nothing passes through it.',
        'In "M", a transition goes to "y", which does not exist.',
        'In "M", x → y has no conditions and no exit time, so it fires at '
            'once.',
        'Layer "Upper": its weight 2.0 is outside 0–1.',
        'Layer "Upper": The entry state "nope" does not exist.',
        'Only one layer may play timelines (an entity has one Timeline '
            'Player), and "Base Layer", "Upper" do.',
      ]);
    });

    test('a nested sub-machine names its whole path', () {
      const graph = AnimatorGraph(
        machines: [
          AnimatorMachine(
            name: 'A',
            machines: [
              AnimatorMachine(
                name: 'B',
                states: [AnimatorState(name: 's', speedParam: 'gone')],
              ),
            ],
          ),
        ],
      );
      expect(graph.validate(), [
        'State "A/B/s" scales its speed by "gone", which is not a parameter.',
      ]);
    });
  });

  group('override sets', () {
    test('play their clips in place of the graph\'s, keeping its logic', () {
      const set = AnimatorOverrideSet(
        graphPath: 'assets/animators/knight.animator.json',
        clips: {'idle': 'goblin_idle', 'walk': 'goblin_walk'},
        atlasPath: 'assets/sprites/goblin.json',
      );
      const graph = AnimatorGraph(
        states: [
          AnimatorState(name: 'idle'),
          AnimatorState(name: 'attack', clip: 'swing'),
          AnimatorState(
            name: 'move',
            blend: AnimatorBlendTree(
              parameter: 'speed',
              motions: [AnimatorBlendMotion(clip: 'walk')],
            ),
          ),
        ],
      );
      final played = set.applyTo(graph);
      expect(played.states[0].clipName, 'goblin_idle');
      expect(played.states[0].name, 'idle', reason: 'names stay');
      expect(played.states[1].clipName, 'swing', reason: 'not in the set');
      expect(played.states[2].blend!.motions.single.clip, 'goblin_walk');

      final text = set.encode();
      final again = AnimatorOverrideSet.parse(text);
      expect(again.encode(), text);
      expect(again.clipFor('walk'), 'goblin_walk');
      expect(
        AnimatorOverrideSet.isOverrideSet('a/b.animoverride.json'),
        isTrue,
      );
      expect(AnimatorOverrideSet.isOverrideSet('a/b.animator.json'), isFalse);
    });

    test('a set from a newer engine is refused, a broken one is a '
        'FormatException', () {
      expect(
        () => AnimatorOverrideSet.fromJson({
          'version': AnimatorOverrideSet.formatVersion + 1,
          'graph': 'g',
        }),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      expect(
        () => AnimatorOverrideSet.fromJson({'graph': 3}),
        throwsFormatException,
      );
      expect(() => AnimatorOverrideSet.parse('[]'), throwsFormatException);
    });
  });

  group('small parts', () {
    test('drivers set, add, pick at random and copy', () {
      Object? read(String p) => p == 'src' ? 7 : null;
      Object drive(AnimatorDriver d, Object? now, AnimatorParameterType t) =>
          d.apply(now, t, read: read);
      const float = AnimatorParameterType.float;
      const integer = AnimatorParameterType.int;
      const boolean = AnimatorParameterType.bool;
      expect(
        drive(const AnimatorDriver(parameter: 'p', value: 3), 1, float),
        3,
      );
      expect(
        drive(
          const AnimatorDriver(
            parameter: 'p',
            op: AnimatorDriverOp.add,
            value: 1,
          ),
          2,
          integer,
        ),
        3,
      );
      expect(
        drive(
          const AnimatorDriver(
            parameter: 'p',
            op: AnimatorDriverOp.copy,
            source: 'src',
          ),
          0,
          float,
        ),
        7.0,
      );
      for (var i = 0; i < 20; i++) {
        final v = drive(
          const AnimatorDriver(
            parameter: 'p',
            op: AnimatorDriverOp.random,
            min: 1,
            max: 3,
          ),
          0,
          integer,
        );
        expect(v, isIn([1, 2, 3]));
      }
      expect(
        drive(
          const AnimatorDriver(
            parameter: 'p',
            op: AnimatorDriverOp.random,
            max: 0,
          ),
          true,
          boolean,
        ),
        isFalse,
      );
      final d = AnimatorDriver.fromJson(
        const AnimatorDriver(
          parameter: 'p',
          op: AnimatorDriverOp.random,
          min: 2,
          max: 5,
          when: AnimatorDriverWhen.exit,
        ).toJson(),
      );
      expect(
        (d.op, d.min, d.max, d.when),
        (AnimatorDriverOp.random, 2.0, 5.0, AnimatorDriverWhen.exit),
      );
    });

    test('crossfade curves start at 0 and end at 1', () {
      for (final c in AnimatorCurve.values) {
        expect(c.at(0), 0, reason: c.name);
        expect(c.at(1), 1, reason: c.name);
        expect(c.at(0.5), inInclusiveRange(0.2, 0.8), reason: c.name);
      }
      expect(AnimatorCurve.easeIn.at(0.5), lessThan(0.5));
      expect(AnimatorCurve.easeOut.at(0.5), greaterThan(0.5));
    });

    test('windows are open from their start up to their end', () {
      const w = AnimatorWindow(name: 'hit', from: 0.3, to: 0.5);
      expect([0.2, 0.3, 0.49, 0.5].map(w.isOpenAt), [false, true, true, false]);
    });
  });

  test("a state's behaviours read back, need format 3, and need an id", () {
    const state = AnimatorState(
      name: 'attack',
      behaviours: [
        AnimatorStateBehaviour(
          id: 'platformer.lockMovement',
          params: {'horizontal': true, 'seconds': 0.25},
        ),
        AnimatorStateBehaviour(id: 'fx.flash'),
      ],
    );
    final json = jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>;
    expect(json['behaviours'], [
      {
        'id': 'platformer.lockMovement',
        'params': {'horizontal': true, 'seconds': 0.25},
      },
      {'id': 'fx.flash'},
    ]);
    final back = AnimatorState.fromJson(json);
    expect(back.behaviours.map((b) => b.id), [
      'platformer.lockMovement',
      'fx.flash',
    ]);
    expect(back.behaviours.first.params['seconds'], 0.25);
    expect(state.neededVersion, 3);
    expect(
      const AnimatorState(name: 'idle').toJson(),
      isNot(contains('behaviours')),
    );
    final graph = AnimatorGraph(
      entry: 'a',
      states: [
        state.copyWith(name: 'a'),
        const AnimatorState(
          name: 'b',
          behaviours: [AnimatorStateBehaviour(id: ' ')],
        ),
      ],
    );
    expect(graph.neededVersion, 3);
    expect(graph.validate(), ['State "b" runs a behaviour with no id.']);
  });

  test('root motion reads back, needs format 3, and can be taken off', () {
    const g = AnimatorGraph(
      entry: 'walk',
      states: [AnimatorState(name: 'walk')],
      rootMotion: AnimatorRootMotion(
        bone: 'hips',
        mode: AnimatorRootMotionMode.full,
      ),
    );
    expect(g.neededVersion, 3);
    expect(g.toJson()['rootMotion'], {'bone': 'hips', 'mode': 'full'});
    final back = AnimatorGraph.parse(g.encode());
    expect(back.rootMotion!.bone, 'hips');
    expect(back.rootMotion!.mode, AnimatorRootMotionMode.full);
    expect(const AnimatorRootMotion().toJson(), isEmpty);
    expect(
      AnimatorGraph.parse(
        const AnimatorGraph(rootMotion: AnimatorRootMotion()).encode(),
      ).rootMotion,
      isNotNull,
      reason: 'an empty object still turns it on',
    );
    final off = g.copyWith(clearRootMotion: true);
    expect(off.rootMotion, isNull);
    expect(off.neededVersion, 1);
  });
}
