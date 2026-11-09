// Blend tree modes (format 3): simple directional, the two freeform modes
// and direct; nested trees taken apart into leaves.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

AnimatorBlendTree _tree(
  AnimatorBlendMode mode,
  List<(String, double, double)> motions,
) => AnimatorBlendTree(
  type: AnimatorBlendType.twoD,
  mode: mode,
  parameter: 'x',
  parameterY: 'y',
  motions: [
    for (final (clip, x, y) in motions)
      AnimatorBlendMotion(clip: clip, x: x, y: y),
  ],
);

/// Idle at the centre and four directions, at a walk's length.
const _compass = [
  ('idle', 0.0, 0.0),
  ('forward', 0.0, 1.0),
  ('right', 1.0, 0.0),
  ('back', 0.0, -1.0),
  ('left', -1.0, 0.0),
];

Map<String, double> _weights(AnimatorBlendTree t, double x, double y) {
  final w = t.weightsOf((p) => p == 'x' ? x : y);
  return {for (var i = 0; i < w.length; i++) t.motions[i].clip: w[i]};
}

Matcher _sumsToOne() => predicate<Map<String, double>>(
  (w) => (w.values.fold(0.0, (a, b) => a + b) - 1).abs() < 1e-9,
  'weights that sum to 1',
);

void main() {
  for (final mode in [
    AnimatorBlendMode.simpleDirectional,
    AnimatorBlendMode.freeformDirectional,
    AnimatorBlendMode.freeformCartesian,
  ]) {
    group(mode.name, () {
      final tree = _tree(mode, _compass);

      test('a motion\'s own point gives it everything', () {
        for (final (clip, x, y) in _compass) {
          final w = _weights(tree, x, y);
          expect(w[clip], closeTo(1, 1e-9), reason: '$clip at ($x, $y)');
        }
      });

      test('weights never go below 0 and always sum to 1', () {
        for (final (x, y) in [
          (0.3, 0.2),
          (0.7, 0.7),
          (-0.4, 0.9),
          (2.0, 0.1),
          (0.0, -0.5),
        ]) {
          final w = _weights(tree, x, y);
          expect(w, _sumsToOne(), reason: '($x, $y)');
          expect(w.values.every((v) => v >= -1e-12), isTrue);
        }
      });

      test('halfway between forward and right, those two carry it', () {
        final w = _weights(tree, 0.7071, 0.7071);
        // The cartesian mode lets the centre in too: it is not meant for
        // directions.
        expect(w['forward']! + w['right']!, greaterThan(0.75));
        expect(w['forward']!, greaterThan(w['idle']!));
        expect(w['forward'], closeTo(w['right']!, 1e-6));
        expect(w['back'], closeTo(0, 1e-6));
        expect(w['left'], closeTo(0, 1e-6));
      });
    });
  }

  test('simple directional: inside the walk ring the centre shares it', () {
    final tree = _tree(AnimatorBlendMode.simpleDirectional, _compass);
    final w = _weights(tree, 0, 0.25);
    expect(w['forward'], closeTo(0.25, 1e-9));
    expect(w['idle'], closeTo(0.75, 1e-9));
  });

  test('freeform directional keeps walk and run of a direction apart by '
      'speed', () {
    final tree = _tree(AnimatorBlendMode.freeformDirectional, [
      ('idle', 0, 0),
      ('walk', 0, 1),
      ('run', 0, 3),
      ('strafe', 1, 0),
    ]);
    final atWalk = _weights(tree, 0, 1);
    expect(atWalk['walk'], closeTo(1, 1e-9));
    final between = _weights(tree, 0, 2);
    expect(between['walk']! + between['run']!, closeTo(1, 1e-6));
    expect(between['walk'], closeTo(0.5, 0.05));
  });

  test('direct: each motion its own parameter, scaled to sum to 1; all 0 '
      'is the first', () {
    const tree = AnimatorBlendTree(
      mode: AnimatorBlendMode.direct,
      motions: [
        AnimatorBlendMotion(clip: 'smile', parameter: 'joy'),
        AnimatorBlendMotion(clip: 'frown', parameter: 'anger'),
      ],
    );
    expect(tree.weightsOf((p) => p == 'joy' ? 3 : 1), [0.75, 0.25]);
    expect(tree.weightsOf((p) => p == 'joy' ? -2 : 1), [0, 1]);
    expect(tree.weightsOf((_) => 0), [1, 0]);
    expect(tree.isTwoD, isFalse);
    expect(tree.parameters, {'joy', 'anger'});
  });

  test('nested trees come apart into leaves, weights and speeds '
      'multiplied', () {
    const tree = AnimatorBlendTree(
      parameter: 'turn',
      motions: [
        AnimatorBlendMotion(
          threshold: 0,
          speed: 2,
          tree: AnimatorBlendTree(
            parameter: 'speed',
            motions: [
              AnimatorBlendMotion(clip: 'walk', threshold: 0),
              AnimatorBlendMotion(clip: 'run', threshold: 1, speed: 1.5),
            ],
          ),
        ),
        AnimatorBlendMotion(clip: 'turn', threshold: 1),
      ],
    );
    final leaves = tree.leaves((p) => p == 'turn' ? 0.5 : 0.5);
    expect(
      [for (final l in leaves) (l.clip, l.weight, l.speed)],
      [('walk', 0.25, 2.0), ('run', 0.25, 3.0), ('turn', 0.5, 1.0)],
    );
    expect(tree.clips, {'walk', 'run', 'turn'});
    expect(tree.parameters, {'turn', 'speed'});
    expect(tree.neededVersion, 3);
  });

  test('weights(x, y) still reads a format 2 tree as it did', () {
    const oneD = AnimatorBlendTree(
      parameter: 'speed',
      motions: [
        AnimatorBlendMotion(clip: 'walk', threshold: 0),
        AnimatorBlendMotion(clip: 'run', threshold: 2),
      ],
    );
    expect(oneD.weights(1), [0.5, 0.5]);
    expect(oneD.neededVersion, 2);
    const twoD = AnimatorBlendTree(
      type: AnimatorBlendType.twoD,
      parameter: 'x',
      parameterY: 'y',
      motions: [
        AnimatorBlendMotion(clip: 'a', x: 0, y: 0),
        AnimatorBlendMotion(clip: 'b', x: 0, y: 2),
      ],
    );
    expect(twoD.weights(0, 2), [0, 1]);
  });

  test('a mode reads back from JSON, and an unknown one is inverse '
      'distance', () {
    final tree = _tree(AnimatorBlendMode.freeformCartesian, _compass);
    expect(AnimatorBlendTree.fromJson(tree.toJson()).mode, tree.mode);
    expect(
      AnimatorBlendTree.fromJson({'type': '2d', 'mode': 'wobbly'}).mode,
      AnimatorBlendMode.inverseDistance,
    );
    expect(
      const AnimatorBlendTree(parameter: 'x').toJson(),
      isNot(contains('mode')),
    );
  });
}
