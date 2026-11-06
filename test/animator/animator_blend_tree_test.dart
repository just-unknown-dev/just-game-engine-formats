// Blend trees: how each motion's weight follows the parameters.
import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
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
}
