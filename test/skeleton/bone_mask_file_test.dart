// Bone masks (`.bonemask.json`): read back as written, what they need
// checked, newer files refused — and the animator's masks naming one.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

const _upper = BoneMaskFile(
  rig: 'assets/models/hero.glb.rig.json',
  space: BoneMaskSpace.mesh,
  entries: [
    BoneMaskEntry(group: 'body'),
    BoneMaskEntry(group: 'head'),
    BoneMaskEntry(group: 'leftArm'),
    BoneMaskEntry(group: 'rightArm'),
    BoneMaskEntry(group: 'hips', weight: 0, recursive: false),
    BoneMaskEntry(bone: 'Spine', blendDepth: 2),
  ],
);

void main() {
  test('a mask reads back as written', () {
    final back = BoneMaskFile.parse(_upper.encode());
    expect(back, _upper);
    expect(back.encode(), _upper.encode());
    expect(const BoneMaskFile().toJson(), {'version': 1, 'entries': []});
    expect(_upper.toJson()['space'], 'mesh');
    expect(const BoneMaskEntry(bone: 'Spine', weight: 0.5).toJson(), {
      'bone': 'Spine',
      'weight': 0.5,
    });
  });

  test('groups name body parts and humanoid bones', () {
    expect(
      const BoneMaskEntry(group: 'leftArm').bodyPart,
      HumanoidBodyPart.leftArm,
    );
    expect(
      const BoneMaskEntry(group: 'spine').humanoidBone,
      HumanoidBone.spine,
    );
    expect(const BoneMaskEntry(group: 'spine').bodyPart, isNull);
    expect(const BoneMaskEntry(bone: 'Tail').label, 'Tail');
  });

  test('says what is wrong', () {
    expect(_upper.validate(), isEmpty);
    expect(
      const BoneMaskFile(entries: [BoneMaskEntry()]).validate().single,
      contains('no bone or group'),
    );
    expect(
      const BoneMaskFile(
        entries: [BoneMaskEntry(bone: 'a', group: 'head')],
      ).validate().single,
      contains('both'),
    );
    expect(
      const BoneMaskFile(
        entries: [BoneMaskEntry(group: 'tail')],
      ).validate().single,
      contains('not a body part'),
    );
    expect(
      const BoneMaskFile(
        defaultWeight: 2,
        entries: [BoneMaskEntry(bone: 'a', weight: -1, blendDepth: -1)],
      ).validate(),
      hasLength(3),
    );
  });

  test('refuses newer files and wrong types', () {
    expect(
      () => BoneMaskFile.fromJson({'version': 2}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
    expect(
      () => BoneMaskFile.fromJson({'default': 'all'}),
      throwsFormatException,
    );
    expect(() => BoneMaskFile.parse('3'), throwsFormatException);
    expect(BoneMaskFile.isMask('a/Upper.BoneMask.json'), isTrue);
  });

  test('an animator mask names a mask file, or blends in mesh space', () {
    const mask = AnimatorMask(asset: 'assets/masks/upper.bonemask.json');
    expect(mask.isEmpty, isFalse);
    expect(AnimatorMask.fromJson(mask.toJson()).asset, mask.asset);
    expect(mask.toJson(), {'asset': 'assets/masks/upper.bonemask.json'});
    const inline = AnimatorMask(bones: ['Spine'], meshSpace: true);
    expect(inline.toJson(), {
      'bones': ['Spine'],
      'meshSpace': true,
    });
    expect(AnimatorMask.fromJson(inline.toJson()).meshSpace, isTrue);
    expect(const AnimatorMask().isEmpty, isTrue);
    expect(const AnimatorMask().toJson(), {'bones': <String>[]});
    final layer = AnimatorLayer(name: 'Upper', mask: mask);
    expect(AnimatorLayer.fromJson(layer.toJson()).mask.asset, mask.asset);
  });

  test('an action can play through a mask of its own', () {
    const action = AnimatorAction(
      clip: 'wave',
      mask: AnimatorMask(asset: 'assets/masks/left_arm.bonemask.json'),
    );
    final back = AnimatorAction.parse(action.encode());
    expect(back.mask.asset, 'assets/masks/left_arm.bonemask.json');
    expect(
      const AnimatorAction(clip: 'x').toJson().containsKey('mask'),
      isFalse,
    );
  });
}
