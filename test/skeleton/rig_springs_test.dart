// A rig's spring bones, colliders and expressions: read back as written
// (defaults left out), laid over a base by name, and checked.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  const tail = RigSpring(
    name: 'tail',
    start: 'tail_01',
    stiffness: 0.5,
    gravity: 0.2,
  );
  const head = RigCollider(bone: 'head', offset: (0, 0.1, 0), radius: 0.12);
  const leg = RigCollider(bone: 'thigh.L', radius: 0.08, tail: (0, -0.4, 0));

  test('springs and colliders read back as written', () {
    const rig = RigFile(springs: [tail], colliders: [head, leg]);
    expect(RigFile.parse(rig.encode()), rig);
    expect(tail.toJson(), {
      'name': 'tail',
      'start': 'tail_01',
      'stiffness': 0.5,
      'gravity': 0.2,
    });
    expect(head.toJson(), {
      'bone': 'head',
      'offset': [0.0, 0.1, 0.0],
      'radius': 0.12,
    });
    expect(RigCollider.fromJson(leg.toJson()), leg);
    expect(RigCollider.fromJson({'bone': 'x', 'offset': 'no'}).offset, (
      0.0,
      0.0,
      0.0,
    ));
    expect(rig.springNamed('tail'), tail);
    expect(rig.springNamed('hair'), isNull);
    expect(leg.copyWith(clearTail: true).tail, isNull);
    expect(rig, isNot(const RigFile(springs: [tail])));
  });

  test('expressions: read back, found by name, laid over, checked', () {
    const happy = RigExpression(
      name: 'happy',
      weights: {'smile': 1, 'eyesSquint': 0.4},
    );
    const rig = RigFile(expressions: [happy]);
    expect(RigFile.parse(rig.encode()), rig);
    expect(rig.expressionNamed('happy'), happy);
    expect(rig.expressionNamed('sad'), isNull);
    expect(
      RigExpression.fromJson({
        'name': 'x',
        'weights': {'a': 1, 'b': 'no'},
      }).weights,
      {'a': 1.0},
    );
    final laid = rig.over(
      const RigFile(
        expressions: [
          RigExpression(name: 'happy'),
          RigExpression(name: 'blink', weights: {'blink': 1}),
        ],
      ),
    );
    expect(laid.expressions.map((e) => e.name), ['happy', 'blink']);
    expect(laid.expressionNamed('happy'), happy);
    expect(
      const RigFile(
        expressions: [
          RigExpression(name: 'a'),
          RigExpression(name: 'a'),
        ],
      ).validate(),
      ['Two expressions are called "a".'],
    );
  });

  test('laid over a base: springs by name, colliders whole', () {
    const base = RigFile(
      springs: [
        RigSpring(name: 'tail', start: 'a'),
        RigSpring(name: 'ears', start: 'ear.L'),
      ],
      colliders: [head],
    );
    final laid = const RigFile(springs: [tail]).over(base);
    expect(laid.springs.map((s) => s.name), ['tail', 'ears']);
    expect(laid.springNamed('tail'), tail);
    expect(laid.colliders, [head]);
    expect(const RigFile(colliders: [leg]).over(base).colliders, [leg]);
  });

  test('says what is wrong', () {
    expect(
      const RigFile(springs: [tail], colliders: [head]).validate(),
      isEmpty,
    );
    expect(
      const RigFile(
        springs: [
          RigSpring(name: 'tail', start: ''),
          RigSpring(name: 'tail', start: 'x', drag: 2),
        ],
        colliders: [RigCollider(bone: '', radius: -1)],
      ).validate(),
      [
        'Spring "tail" needs a first bone.',
        'Two springs are called "tail".',
        'Spring "tail": drag is 0 to 1.',
        'A collider is on no bone.',
        'A collider on "" has a radius below 0.',
      ],
    );
  });
}
