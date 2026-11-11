// Finding a skeleton's humanoid bones from its names and tree, on the rigs
// tools make: the third-person hero (Unity names), the mannequin, Mixamo,
// Unreal 5's Manny, VRoid and Rigify — and by the tree where names say
// nothing.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

/// A skeleton from `(name, parent name)` pairs, parents first.
(List<String?>, List<int>) _tree(List<(String, String?)> bones) {
  final names = <String?>[for (final b in bones) b.$1];
  final parents = [
    for (final b in bones) b.$2 == null ? -1 : names.indexOf(b.$2),
  ];
  return (names, parents);
}

/// [side]'s arm and hand with fingers named by [name], under [parent].
List<(String, String?)> _arm(
  String parent,
  String Function(String part) name, {
  bool shoulder = true,
  List<String> fingers = const [],
}) {
  final out = <(String, String?)>[];
  var at = parent;
  for (final part in [if (shoulder) 'shoulder', 'upper', 'lower', 'hand']) {
    out.add((name(part), at));
    at = name(part);
  }
  for (final f in fingers) {
    out.add((f, name('hand')));
  }
  return out;
}

HumanoidAutoMapResult _map(List<(String, String?)> bones) {
  final (names, parents) = _tree(bones);
  return HumanoidAutoMap.map(names, parents);
}

void main() {
  test('names are read for their side and what is left', () {
    for (final (raw, side, flat) in const [
      ('UpperArm.L', HumanoidSide.left, 'upperarm'),
      ('mixamorig:LeftArm', HumanoidSide.left, 'arm'),
      ('mixamorig7:RightHandIndex2', HumanoidSide.right, 'handindex2'),
      ('upperarm_l', HumanoidSide.left, 'upperarm'),
      ('J_Bip_R_LowerLeg', HumanoidSide.right, 'lowerleg'),
      ('J_Bip_C_Hips', HumanoidSide.center, 'hips'),
      ('DEF-thigh.L.001', HumanoidSide.left, 'thigh001'),
      ('L_Hand', HumanoidSide.left, 'hand'),
      ('Thumb Proximal Left', HumanoidSide.left, 'thumbproximal'),
      ('ball_l', HumanoidSide.left, 'ball'),
    ]) {
      expect(HumanoidAutoMap.normalise(raw), (side, flat), reason: raw);
    }
  });

  test('the third-person hero (Unity names)', () {
    final r = _map([
      ('Armature', null),
      ('Hips', 'Armature'),
      ('Spine', 'Hips'),
      ('Chest', 'Spine'),
      ('UpperChest', 'Chest'),
      ('Neck', 'UpperChest'),
      ('Head', 'Neck'),
      for (final s in ['L', 'R']) ...[
        ..._arm(
          'UpperChest',
          (p) => switch (p) {
            'shoulder' => 'Shoulder.$s',
            'upper' => 'UpperArm.$s',
            'lower' => 'LowerArm.$s',
            _ => 'Hand.$s',
          },
          fingers: ['Thumb1.$s', 'Index1.$s'],
        ),
        ('Thumb2.$s', 'Thumb1.$s'),
        ('Thumb3.$s', 'Thumb2.$s'),
        ('Index2.$s', 'Index1.$s'),
        ('Index3.$s', 'Index2.$s'),
        ('UpperLeg.$s', 'Hips'),
        ('LowerLeg.$s', 'UpperLeg.$s'),
        ('Foot.$s', 'LowerLeg.$s'),
        ('Toes.$s', 'Foot.$s'),
      ],
    ]);
    expect(r.isComplete, isTrue, reason: '${r.notes}');
    expect(r.humanoid[HumanoidBone.hips], 'Hips');
    expect(r.humanoid[HumanoidBone.chest], 'Chest');
    expect(r.humanoid[HumanoidBone.upperChest], 'UpperChest');
    expect(r.humanoid[HumanoidBone.leftShoulder], 'Shoulder.L');
    expect(r.humanoid[HumanoidBone.rightLowerArm], 'LowerArm.R');
    expect(r.humanoid[HumanoidBone.leftToes], 'Toes.L');
    expect(r.humanoid[HumanoidBone.leftThumbMetacarpal], 'Thumb1.L');
    expect(r.humanoid[HumanoidBone.leftThumbDistal], 'Thumb3.L');
    expect(r.humanoid[HumanoidBone.rightIndexIntermediate], 'Index2.R');
  });

  test('the mannequin', () {
    final r = _map([
      ('hips', null),
      ('spine', 'hips'),
      ('chest', 'spine'),
      ('head', 'chest'),
      for (final s in ['L', 'R']) ...[
        ('upper_arm.$s', 'chest'),
        ('forearm.$s', 'upper_arm.$s'),
        ('hand.$s', 'forearm.$s'),
        ('thigh.$s', 'hips'),
        ('shin.$s', 'thigh.$s'),
        ('foot.$s', 'shin.$s'),
      ],
    ]);
    expect(r.isComplete, isTrue, reason: '${r.notes}');
    expect(r.humanoid[HumanoidBone.spine], 'spine');
    expect(r.humanoid[HumanoidBone.chest], 'chest');
    expect(r.humanoid[HumanoidBone.leftUpperArm], 'upper_arm.L');
    expect(r.humanoid[HumanoidBone.leftLowerArm], 'forearm.L');
    expect(r.humanoid[HumanoidBone.rightUpperLeg], 'thigh.R');
    expect(r.humanoid[HumanoidBone.rightLowerLeg], 'shin.R');
    expect(r.humanoid.containsKey(HumanoidBone.neck), isFalse);
  });

  test('Mixamo', () {
    String m(String n) => 'mixamorig:$n';
    final r = _map([
      (m('Hips'), null),
      (m('Spine'), m('Hips')),
      (m('Spine1'), m('Spine')),
      (m('Spine2'), m('Spine1')),
      (m('Neck'), m('Spine2')),
      (m('Head'), m('Neck')),
      (m('HeadTop_End'), m('Head')),
      for (final s in ['Left', 'Right']) ...[
        ..._arm(
          m('Spine2'),
          (p) => m(switch (p) {
            'shoulder' => '${s}Shoulder',
            'upper' => '${s}Arm',
            'lower' => '${s}ForeArm',
            _ => '${s}Hand',
          }),
          fingers: [m('${s}HandThumb1'), m('${s}HandIndex1')],
        ),
        (m('${s}HandThumb2'), m('${s}HandThumb1')),
        (m('${s}HandThumb3'), m('${s}HandThumb2')),
        (m('${s}HandThumb4'), m('${s}HandThumb3')),
        (m('${s}UpLeg'), m('Hips')),
        (m('${s}Leg'), m('${s}UpLeg')),
        (m('${s}Foot'), m('${s}Leg')),
        (m('${s}ToeBase'), m('${s}Foot')),
        (m('${s}Toe_End'), m('${s}ToeBase')),
      ],
    ]);
    expect(r.isComplete, isTrue, reason: '${r.notes}');
    expect(r.humanoid[HumanoidBone.spine], m('Spine'));
    expect(r.humanoid[HumanoidBone.chest], m('Spine1'));
    expect(r.humanoid[HumanoidBone.upperChest], m('Spine2'));
    expect(r.humanoid[HumanoidBone.leftUpperArm], m('LeftArm'));
    expect(r.humanoid[HumanoidBone.leftLowerArm], m('LeftForeArm'));
    expect(r.humanoid[HumanoidBone.leftUpperLeg], m('LeftUpLeg'));
    expect(r.humanoid[HumanoidBone.leftLowerLeg], m('LeftLeg'));
    expect(r.humanoid[HumanoidBone.rightToes], m('RightToeBase'));
    expect(r.humanoid[HumanoidBone.leftThumbMetacarpal], m('LeftHandThumb1'));
    expect(r.humanoid[HumanoidBone.leftThumbDistal], m('LeftHandThumb3'));
    expect(r.humanoid[HumanoidBone.leftIndexProximal], m('LeftHandIndex1'));
  });

  test('Unreal 5 (Manny): twist and IK bones left out', () {
    final r = _map([
      ('root', null),
      ('pelvis', 'root'),
      ('spine_01', 'pelvis'),
      ('spine_02', 'spine_01'),
      ('spine_03', 'spine_02'),
      ('spine_04', 'spine_03'),
      ('spine_05', 'spine_04'),
      ('neck_01', 'spine_05'),
      ('neck_02', 'neck_01'),
      ('head', 'neck_02'),
      ('ik_foot_root', 'root'),
      ('ik_foot_l', 'ik_foot_root'),
      for (final s in ['l', 'r']) ...[
        ..._arm(
          'spine_05',
          (p) => switch (p) {
            'shoulder' => 'clavicle_$s',
            'upper' => 'upperarm_$s',
            'lower' => 'lowerarm_$s',
            _ => 'hand_$s',
          },
          fingers: ['index_metacarpal_$s', 'thumb_01_$s'],
        ),
        ('upperarm_twist_01_$s', 'upperarm_$s'),
        ('index_01_$s', 'index_metacarpal_$s'),
        ('index_02_$s', 'index_01_$s'),
        ('thigh_$s', 'pelvis'),
        ('thigh_twist_01_$s', 'thigh_$s'),
        ('calf_$s', 'thigh_$s'),
        ('foot_$s', 'calf_$s'),
        ('ball_$s', 'foot_$s'),
      ],
    ]);
    expect(r.isComplete, isTrue, reason: '${r.notes}');
    expect(r.humanoid[HumanoidBone.hips], 'pelvis');
    expect(r.humanoid[HumanoidBone.spine], 'spine_01');
    expect(r.humanoid[HumanoidBone.upperChest], 'spine_05');
    expect(r.humanoid[HumanoidBone.neck], 'neck_01');
    expect(r.humanoid[HumanoidBone.leftShoulder], 'clavicle_l');
    expect(r.humanoid[HumanoidBone.leftUpperArm], 'upperarm_l');
    expect(r.humanoid[HumanoidBone.rightLowerLeg], 'calf_r');
    expect(r.humanoid[HumanoidBone.leftToes], 'ball_l');
    expect(r.humanoid[HumanoidBone.leftIndexProximal], 'index_01_l');
    expect(r.humanoid.values, isNot(contains('ik_foot_l')));
    expect(r.humanoid.values, isNot(contains('upperarm_twist_01_l')));
  });

  test('VRoid', () {
    String b(String side, String n) => 'J_Bip_${side}_$n';
    final r = _map([
      (b('C', 'Hips'), null),
      (b('C', 'Spine'), b('C', 'Hips')),
      (b('C', 'Chest'), b('C', 'Spine')),
      (b('C', 'UpperChest'), b('C', 'Chest')),
      (b('C', 'Neck'), b('C', 'UpperChest')),
      (b('C', 'Head'), b('C', 'Neck')),
      for (final s in ['L', 'R']) ...[
        ..._arm(
          b('C', 'UpperChest'),
          (p) => b(s, switch (p) {
            'shoulder' => 'Shoulder',
            'upper' => 'UpperArm',
            'lower' => 'LowerArm',
            _ => 'Hand',
          }),
          fingers: [b(s, 'Index1')],
        ),
        (b(s, 'UpperLeg'), b('C', 'Hips')),
        (b(s, 'LowerLeg'), b(s, 'UpperLeg')),
        (b(s, 'Foot'), b(s, 'LowerLeg')),
        (b(s, 'ToeBase'), b(s, 'Foot')),
        ('J_Sec_${s}_Bust1', b('C', 'UpperChest')),
      ],
    ]);
    expect(r.isComplete, isTrue, reason: '${r.notes}');
    expect(r.humanoid[HumanoidBone.leftUpperArm], b('L', 'UpperArm'));
    expect(r.humanoid[HumanoidBone.rightFoot], b('R', 'Foot'));
    expect(r.humanoid[HumanoidBone.leftIndexProximal], b('L', 'Index1'));
  });

  test('Rigify: the numbered spine, twist segments, f_ fingers', () {
    final r = _map([
      ('DEF-spine', null),
      ('DEF-spine.001', 'DEF-spine'),
      ('DEF-spine.002', 'DEF-spine.001'),
      ('DEF-spine.003', 'DEF-spine.002'),
      ('DEF-spine.004', 'DEF-spine.003'),
      ('DEF-spine.005', 'DEF-spine.004'),
      ('DEF-spine.006', 'DEF-spine.005'),
      for (final s in ['L', 'R']) ...[
        ('DEF-shoulder.$s', 'DEF-spine.003'),
        ('DEF-upper_arm.$s', 'DEF-shoulder.$s'),
        ('DEF-upper_arm.$s.001', 'DEF-upper_arm.$s'),
        ('DEF-forearm.$s', 'DEF-upper_arm.$s.001'),
        ('DEF-forearm.$s.001', 'DEF-forearm.$s'),
        ('DEF-hand.$s', 'DEF-forearm.$s.001'),
        ('DEF-f_index.01.$s', 'DEF-hand.$s'),
        ('DEF-f_index.02.$s', 'DEF-f_index.01.$s'),
        ('DEF-thigh.$s', 'DEF-spine'),
        ('DEF-thigh.$s.001', 'DEF-thigh.$s'),
        ('DEF-shin.$s', 'DEF-thigh.$s.001'),
        ('DEF-shin.$s.001', 'DEF-shin.$s'),
        ('DEF-foot.$s', 'DEF-shin.$s.001'),
        ('DEF-toe.$s', 'DEF-foot.$s'),
      ],
    ]);
    expect(r.isComplete, isTrue, reason: '${r.notes}');
    expect(r.humanoid[HumanoidBone.hips], 'DEF-spine');
    expect(r.humanoid[HumanoidBone.spine], 'DEF-spine.001');
    expect(r.humanoid[HumanoidBone.upperChest], 'DEF-spine.003');
    expect(r.humanoid[HumanoidBone.neck], 'DEF-spine.004');
    expect(r.humanoid[HumanoidBone.head], 'DEF-spine.006');
    expect(r.humanoid[HumanoidBone.leftUpperArm], 'DEF-upper_arm.L');
    expect(r.humanoid[HumanoidBone.leftLowerArm], 'DEF-forearm.L');
    expect(r.humanoid[HumanoidBone.rightLowerLeg], 'DEF-shin.R');
    expect(r.humanoid[HumanoidBone.leftIndexProximal], 'DEF-f_index.01.L');
  });

  test('says what it could not find; only candidates count', () {
    final (names, parents) = _tree([
      ('root', null),
      ('body', 'root'),
      ('tail_01', 'body'),
    ]);
    final r = HumanoidAutoMap.map(names, parents);
    expect(r.isComplete, isFalse);
    expect(r.missingRequired, contains(HumanoidBone.hips));
    expect(r.notes, contains('No hips found.'));
    final hero = _tree([('Hips', null), ('Spine', 'Hips')]);
    final none = HumanoidAutoMap.map(hero.$1, hero.$2, candidates: {1});
    expect(none.humanoid.containsKey(HumanoidBone.hips), isFalse);
    expect(r.toRig().humanoid, r.humanoid);
  });
}
