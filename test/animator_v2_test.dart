// Animator graph format 2: crossfading transitions and blend trees, written
// only when used — a graph that needs neither stays a version 1 file.
import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

const _v1 = AnimatorGraph(
  parameters: [
    AnimatorParameter(name: 'speed'),
    AnimatorParameter(name: 'jump', type: AnimatorParameterType.trigger),
  ],
  states: [
    AnimatorState(name: 'idle', x: 10, y: 20),
    AnimatorState(name: 'run', clip: 'run_cycle', speed: 1.5),
  ],
  transitions: [
    AnimatorTransition(
      from: 'idle',
      to: 'run',
      conditions: [
        AnimatorCondition(
          parameter: 'speed',
          op: AnimatorOp.greater,
          value: 0.1,
        ),
      ],
    ),
  ],
  entry: 'idle',
);

void main() {
  test(
    'a graph without version 2 features is written exactly as version 1',
    () {
      final text = _v1.encode();
      expect(jsonDecode(text)['version'], 1);
      expect(_v1.usesVersion2, isFalse);
      // Read and written again: the same bytes.
      expect(AnimatorGraph.parse(text).encode(), text);
    },
  );

  test(
    'a crossfade or a blend tree makes it version 2, and both read back',
    () {
      final graph = _v1.copyWith(
        states: [
          ..._v1.states,
          const AnimatorState(
            name: 'move',
            blend: AnimatorBlendTree(
              parameter: 'speed',
              motions: [
                AnimatorBlendMotion(clip: 'walk', threshold: 1),
                AnimatorBlendMotion(clip: 'run', threshold: 4, speed: 1.2),
              ],
            ),
          ),
        ],
        transitions: [
          const AnimatorTransition(from: 'idle', to: 'move', duration: 0.25),
        ],
      );
      expect(graph.usesVersion2, isTrue);
      final text = graph.encode();
      expect(jsonDecode(text)['version'], 2);
      final back = AnimatorGraph.parse(text);
      expect(back.transitions.single.duration, 0.25);
      final tree = back.stateNamed('move')!.blend!;
      expect(tree.type, AnimatorBlendType.oneD);
      expect(tree.parameter, 'speed');
      expect(
        [for (final m in tree.motions) (m.clip, m.threshold, m.speed)],
        [('walk', 1.0, 1.0), ('run', 4.0, 1.2)],
      );
      expect(back.encode(), text);
    },
  );

  test('1-D weights: shared between the neighbours, held past the ends', () {
    const tree = AnimatorBlendTree(
      parameter: 's',
      motions: [
        AnimatorBlendMotion(clip: 'run', threshold: 6),
        AnimatorBlendMotion(clip: 'idle', threshold: 0),
        AnimatorBlendMotion(clip: 'walk', threshold: 2),
      ],
    );
    expect(tree.weights(-1), [0, 1, 0]);
    expect(tree.weights(1), [0, 0.5, 0.5]);
    expect(tree.weights(4), [0.5, 0, 0.5]);
    expect(tree.weights(9), [1, 0, 0]);
  });

  test('2-D weights: nearest counts most, an exact match takes all', () {
    const tree = AnimatorBlendTree(
      type: AnimatorBlendType.twoD,
      parameter: 'x',
      parameterY: 'y',
      motions: [
        AnimatorBlendMotion(clip: 'forward', y: 1),
        AnimatorBlendMotion(clip: 'right', x: 1),
        AnimatorBlendMotion(clip: 'left', x: -1),
      ],
    );
    expect(tree.weights(0, 1), [1, 0, 0]);
    final w = tree.weights(0.5, 0.5);
    expect(w.reduce((a, b) => a + b), closeTo(1, 1e-12));
    expect(w[1], greaterThan(w[2]));
    expect(jsonDecode(jsonEncode(tree.toJson()))['parameterY'], 'y');
  });

  test('validate() finds blend tree and crossfade problems too', () {
    final graph = _v1.copyWith(
      states: [
        ..._v1.states,
        const AnimatorState(
          name: 'move',
          blend: AnimatorBlendTree(
            parameter: 'jump',
            motions: [AnimatorBlendMotion(clip: '')],
          ),
        ),
      ],
      transitions: [
        const AnimatorTransition(
          from: 'idle',
          to: 'nowhere',
          hasExitTime: true,
          duration: -1,
        ),
      ],
    );
    expect(graph.validate(), [
      'State "move" blends by "jump", which is not a number.',
      'State "move" has a blend motion with no clip.',
      'A transition goes to "nowhere", which does not exist.',
      'idle → nowhere has a negative duration.',
    ]);
  });

  test('a graph from a newer engine is refused', () {
    expect(
      () => AnimatorGraph.fromJson({'version': 3, 'states': <Object>[]}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
  });
}
