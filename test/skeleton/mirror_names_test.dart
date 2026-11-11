// Left and right in bone names: each tool's way of naming a side turned
// to the other, names with no side left alone, a skeleton's twins found
// (a rig's pairs first); and a rig's mirror pairs read back and checked.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('every way of naming a side turns to the other', () {
    const pairs = {
      'hand.L': 'hand.R',
      'upper_arm.l': 'upper_arm.r',
      'Foot_R': 'Foot_L',
      'thigh-L': 'thigh-R',
      'Hand L': 'Hand R',
      'mixamorig:LeftHand': 'mixamorig:RightHand',
      'hand_left': 'hand_right',
      'LEFT_EYE': 'RIGHT_EYE',
      'J_Bip_L_UpperArm': 'J_Bip_R_UpperArm',
      'L_clavicle': 'R_clavicle',
      'r.ear': 'l.ear',
      'UpperArm.L': 'UpperArm.R',
    };
    for (final e in pairs.entries) {
      expect(MirrorNames.otherSide(e.key), e.value, reason: e.key);
      expect(MirrorNames.otherSide(e.value), e.key, reason: e.value);
    }
    for (final centre in ['hips', 'spine_01', 'Head', 'J_Bip_C_Neck', 'tail']) {
      expect(MirrorNames.otherSide(centre), isNull, reason: centre);
    }
  });

  test('a skeleton\'s twins: by name, by the rig first, else itself', () {
    final names = [
      'hips',
      'hand.L',
      'hand.R',
      'wing_a',
      'wing_b',
      'ear.L',
      null,
    ];
    expect(MirrorNames.pairs(names), [0, 2, 1, 3, 4, 5, 6]);
    expect(MirrorNames.pairs(names, explicit: const {'wing_b': 'wing_a'}), [
      0,
      2,
      1,
      4,
      3,
      5,
      6,
    ]);
  });

  test('a rig\'s mirror pairs read back, either way round, checked', () {
    const rig = RigFile(mirror: {'wing_a': 'wing_b'});
    expect(RigFile.parse(rig.encode()), rig);
    expect(rig.mirrorOf('wing_a'), 'wing_b');
    expect(rig.mirrorOf('wing_b'), 'wing_a');
    expect(rig.mirrorOf('hips'), isNull);
    expect(rig, isNot(const RigFile()));
    expect(const RigFile(mirror: {'fin': 'wing_a'}).over(rig).mirror, {
      'wing_a': 'wing_b',
      'fin': 'wing_a',
    });
    expect(rig.validate(), isEmpty);
    expect(const RigFile(mirror: {'a': 'b', 'c': 'b'}).validate(), [
      'Bone "b" has two mirror twins.',
    ]);
  });
}
