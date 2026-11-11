// Rigs (`<model>.rig.json`) and the humanoid bone set: read back as
// written, what they need checked, newer files refused, sidecar paths,
// laying one over another.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

/// The third-person hero's names.
const _hero = <HumanoidBone, String>{
  HumanoidBone.hips: 'Hips',
  HumanoidBone.spine: 'Spine',
  HumanoidBone.chest: 'Chest',
  HumanoidBone.head: 'Head',
  HumanoidBone.leftUpperLeg: 'UpperLeg.L',
  HumanoidBone.leftLowerLeg: 'LowerLeg.L',
  HumanoidBone.leftFoot: 'Foot.L',
  HumanoidBone.rightUpperLeg: 'UpperLeg.R',
  HumanoidBone.rightLowerLeg: 'LowerLeg.R',
  HumanoidBone.rightFoot: 'Foot.R',
  HumanoidBone.leftUpperArm: 'UpperArm.L',
  HumanoidBone.leftLowerArm: 'LowerArm.L',
  HumanoidBone.leftHand: 'Hand.L',
  HumanoidBone.rightUpperArm: 'UpperArm.R',
  HumanoidBone.rightLowerArm: 'LowerArm.R',
  HumanoidBone.rightHand: 'Hand.R',
};

void main() {
  group('the humanoid set', () {
    test('is VRM 1.0: 55 bones, 15 required', () {
      expect(HumanoidBone.values, hasLength(55));
      expect(HumanoidBone.required.map((b) => b.key).toSet(), {
        'hips',
        'spine',
        'head',
        'leftUpperLeg',
        'leftLowerLeg',
        'leftFoot',
        'rightUpperLeg',
        'rightLowerLeg',
        'rightFoot',
        'leftUpperArm',
        'leftLowerArm',
        'leftHand',
        'rightUpperArm',
        'rightLowerArm',
        'rightHand',
      });
      expect(HumanoidBone.values.where((b) => b.isFinger), hasLength(30));
    });

    test('every bone hangs from the hips', () {
      for (final b in HumanoidBone.values) {
        if (b == HumanoidBone.hips) continue;
        expect(b.isBelow(HumanoidBone.hips), isTrue, reason: b.key);
      }
      expect(
        HumanoidBone.leftIndexDistal.isBelow(HumanoidBone.leftHand),
        isTrue,
      );
      expect(HumanoidBone.leftHand.isBelow(HumanoidBone.rightHand), isFalse);
    });

    test('mirrors pair left with right', () {
      for (final b in HumanoidBone.values) {
        expect(b.mirror.mirror, b, reason: b.key);
        expect(
          b.mirror.part.name.replaceAll('left', '').replaceAll('right', ''),
          b.part.name.replaceAll('left', '').replaceAll('right', ''),
        );
      }
      expect(
        HumanoidBone.leftThumbDistal.mirror,
        HumanoidBone.rightThumbDistal,
      );
      expect(HumanoidBone.spine.mirror, HumanoidBone.spine);
      expect(HumanoidBone.fromKey('rightToes'), HumanoidBone.rightToes);
      expect(HumanoidBone.fromKey('tail'), isNull);
    });
  });

  group('a rig', () {
    const rig = RigFile(
      humanoid: _hero,
      root: 'Hips',
      forward: RigAxis.negativeZ,
      base: 'assets/rigs/human.rig.json',
    );

    test('reads back as written', () {
      final back = RigFile.parse(rig.encode());
      expect(back, rig);
      expect(back.encode(), rig.encode());
      expect(const RigFile().toJson(), {'version': 1});
      expect(rig.toJson()['forward'], '-z');
      expect(rig.toJson().containsKey('up'), isFalse);
      expect(
        (rig.toJson()['humanoid'] as Map).keys.first,
        'hips',
        reason: 'written in the set\'s order',
      );
    });

    test('looks bones up both ways', () {
      expect(rig.boneOf(HumanoidBone.leftHand), 'Hand.L');
      expect(rig.boneOf(HumanoidBone.jaw), isNull);
      expect(rig.humanoidOf('Foot.R'), HumanoidBone.rightFoot);
      expect(rig.humanoidOf('Tail'), isNull);
      expect(rig.isHumanoid, isTrue);
      expect(const RigFile().isHumanoid, isFalse);
    });

    test('says what is wrong', () {
      expect(rig.validate(), isEmpty);
      final partial = rig.withBone(HumanoidBone.leftFoot, null);
      expect(partial.missingRequired, [HumanoidBone.leftFoot]);
      expect(partial.validate().single, contains('leftFoot'));
      final twice = rig.withBone(HumanoidBone.chest, 'Spine');
      expect(twice.validate().single, contains('"Spine"'));
      expect(
        const RigFile(up: RigAxis.negativeZ).validate().single,
        contains('same axis'),
      );
      expect(const RigFile().validate(), isEmpty, reason: 'not humanoid');
    });

    test('skips humanoid keys it does not know, refuses newer files', () {
      final r = RigFile.fromJson({
        'humanoid': {'hips': 'pelvis', 'tail': 'tail_01', 'spine': 3},
      });
      expect(r.humanoid, {HumanoidBone.hips: 'pelvis'});
      expect(
        () => RigFile.fromJson({'version': 2}),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      expect(() => RigFile.fromJson({'root': 3}), throwsFormatException);
      expect(() => RigFile.parse('[]'), throwsFormatException);
    });

    test('is saved beside its model', () {
      expect(
        RigFile.sidecarOf('assets/models/hero.glb'),
        'assets/models/hero.glb.rig.json',
      );
      expect(
        RigFile.modelOf('assets/models/hero.glb.rig.json'),
        'assets/models/hero.glb',
      );
      expect(RigFile.modelOf('hero.glb'), isNull);
      expect(RigFile.isRig('A/B.RIG.JSON'), isTrue);
    });

    test('lays over a base', () {
      const under = RigFile(
        humanoid: {HumanoidBone.hips: 'pelvis', HumanoidBone.jaw: 'jaw'},
        root: 'root',
        base: 'deeper.rig.json',
      );
      final r = const RigFile(
        humanoid: {HumanoidBone.hips: 'Hips'},
      ).over(under);
      expect(r.humanoid, {HumanoidBone.hips: 'Hips', HumanoidBone.jaw: 'jaw'});
      expect(r.root, 'root');
      expect(r.base, 'deeper.rig.json');
    });

    test('names chains of bones, laid over and checked', () {
      const tail = RigChain(name: 'tail', start: 'tail_01', end: 'tail_08');
      const r = RigFile(chains: [tail]);
      expect(r.toJson()['chains'], [
        {'name': 'tail', 'start': 'tail_01', 'end': 'tail_08'},
      ]);
      expect(RigFile.parse(r.encode()), r);
      expect(r.chainNamed('tail'), tail);
      expect(r.chainNamed('wing'), isNull);
      expect(r, isNot(const RigFile()));
      const leg = RigChain(name: 'leg', start: 'a', end: 'b', ik: true);
      expect(leg.toJson()['ik'], isTrue);
      expect(RigChain.fromJson(leg.toJson()), leg);
      expect(leg, isNot(leg.copyWith(ik: false)));
      final laid = r.over(
        const RigFile(
          chains: [
            RigChain(name: 'tail', start: 'a', end: 'b'),
            RigChain(name: 'wing', start: 'w1', end: 'w3'),
          ],
        ),
      );
      expect(laid.chains.map((c) => c.name), ['tail', 'wing']);
      expect(laid.chainNamed('tail'), tail, reason: 'the top rig wins');
      expect(r.validate(), isEmpty);
      expect(
        const RigFile(
          chains: [
            tail,
            RigChain(name: 'tail', start: 'x', end: ''),
          ],
        ).validate(),
        [
          'Two chains are called "tail".',
          'Chain "tail" needs a first and a last bone.',
        ],
      );
    });
  });
}
