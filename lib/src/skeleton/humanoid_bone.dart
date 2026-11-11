/// The humanoid skeleton every rig maps its bones to: VRM 1.0's 55 bones.
library;

/// A part of a humanoid body, as a bone mask picks it (Unity's avatar-mask
/// figure).
enum HumanoidBodyPart {
  /// Hips, spine and chest.
  body,

  /// Neck, head, eyes and jaw.
  head,

  /// Left shoulder, upper and lower arm.
  leftArm,

  /// Left hand and its fingers.
  leftHand,

  /// Right shoulder, upper and lower arm.
  rightArm,

  /// Right hand and its fingers.
  rightHand,

  /// Left upper and lower leg, foot and toes.
  leftLeg,

  /// Right upper and lower leg, foot and toes.
  rightLeg,
}

/// Which side of the body a bone is on.
enum HumanoidSide {
  /// Down the middle.
  center,

  /// The character's own left.
  left,

  /// The character's own right.
  right,
}

/// A bone of the humanoid skeleton (VRM 1.0's set, by its names): what a
/// rig maps a model's own bones to, so clips, masks and IK made for one
/// humanoid work on every other.
///
/// The 15 [isRequired] bones are what any humanoid has; the rest are used
/// when a model has them. [parent] is the bone it hangs from in the full
/// set; a model without that one hangs it from the nearest it does have.
enum HumanoidBone {
  /// The pelvis: the root of the body.
  hips(null, HumanoidBodyPart.body, required: true),

  /// The lower spine.
  spine(hips, HumanoidBodyPart.body, required: true),

  /// The chest.
  chest(spine, HumanoidBodyPart.body),

  /// The upper chest.
  upperChest(chest, HumanoidBodyPart.body),

  /// The neck.
  neck(upperChest, HumanoidBodyPart.head),

  /// The head.
  head(neck, HumanoidBodyPart.head, required: true),

  /// The left eye.
  leftEye(head, HumanoidBodyPart.head, side: HumanoidSide.left),

  /// The right eye.
  rightEye(head, HumanoidBodyPart.head, side: HumanoidSide.right),

  /// The jaw.
  jaw(head, HumanoidBodyPart.head),

  /// The left thigh.
  leftUpperLeg(
    hips,
    HumanoidBodyPart.leftLeg,
    required: true,
    side: HumanoidSide.left,
  ),

  /// The left shin.
  leftLowerLeg(
    leftUpperLeg,
    HumanoidBodyPart.leftLeg,
    required: true,
    side: HumanoidSide.left,
  ),

  /// The left foot.
  leftFoot(
    leftLowerLeg,
    HumanoidBodyPart.leftLeg,
    required: true,
    side: HumanoidSide.left,
  ),

  /// The left toes.
  leftToes(leftFoot, HumanoidBodyPart.leftLeg, side: HumanoidSide.left),

  /// The right thigh.
  rightUpperLeg(
    hips,
    HumanoidBodyPart.rightLeg,
    required: true,
    side: HumanoidSide.right,
  ),

  /// The right shin.
  rightLowerLeg(
    rightUpperLeg,
    HumanoidBodyPart.rightLeg,
    required: true,
    side: HumanoidSide.right,
  ),

  /// The right foot.
  rightFoot(
    rightLowerLeg,
    HumanoidBodyPart.rightLeg,
    required: true,
    side: HumanoidSide.right,
  ),

  /// The right toes.
  rightToes(rightFoot, HumanoidBodyPart.rightLeg, side: HumanoidSide.right),

  /// The left collarbone.
  leftShoulder(upperChest, HumanoidBodyPart.leftArm, side: HumanoidSide.left),

  /// The left upper arm.
  leftUpperArm(
    leftShoulder,
    HumanoidBodyPart.leftArm,
    required: true,
    side: HumanoidSide.left,
  ),

  /// The left forearm.
  leftLowerArm(
    leftUpperArm,
    HumanoidBodyPart.leftArm,
    required: true,
    side: HumanoidSide.left,
  ),

  /// The left hand.
  leftHand(
    leftLowerArm,
    HumanoidBodyPart.leftHand,
    required: true,
    side: HumanoidSide.left,
  ),

  /// The right collarbone.
  rightShoulder(
    upperChest,
    HumanoidBodyPart.rightArm,
    side: HumanoidSide.right,
  ),

  /// The right upper arm.
  rightUpperArm(
    rightShoulder,
    HumanoidBodyPart.rightArm,
    required: true,
    side: HumanoidSide.right,
  ),

  /// The right forearm.
  rightLowerArm(
    rightUpperArm,
    HumanoidBodyPart.rightArm,
    required: true,
    side: HumanoidSide.right,
  ),

  /// The right hand.
  rightHand(
    rightLowerArm,
    HumanoidBodyPart.rightHand,
    required: true,
    side: HumanoidSide.right,
  ),

  /// Left thumb, first bone.
  leftThumbMetacarpal(
    leftHand,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left thumb, second bone.
  leftThumbProximal(
    leftThumbMetacarpal,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left thumb, tip bone.
  leftThumbDistal(
    leftThumbProximal,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left index finger, first bone.
  leftIndexProximal(
    leftHand,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left index finger, middle bone.
  leftIndexIntermediate(
    leftIndexProximal,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left index finger, tip bone.
  leftIndexDistal(
    leftIndexIntermediate,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left middle finger, first bone.
  leftMiddleProximal(
    leftHand,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left middle finger, middle bone.
  leftMiddleIntermediate(
    leftMiddleProximal,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left middle finger, tip bone.
  leftMiddleDistal(
    leftMiddleIntermediate,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left ring finger, first bone.
  leftRingProximal(
    leftHand,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left ring finger, middle bone.
  leftRingIntermediate(
    leftRingProximal,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left ring finger, tip bone.
  leftRingDistal(
    leftRingIntermediate,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left little finger, first bone.
  leftLittleProximal(
    leftHand,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left little finger, middle bone.
  leftLittleIntermediate(
    leftLittleProximal,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Left little finger, tip bone.
  leftLittleDistal(
    leftLittleIntermediate,
    HumanoidBodyPart.leftHand,
    side: HumanoidSide.left,
  ),

  /// Right thumb, first bone.
  rightThumbMetacarpal(
    rightHand,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right thumb, second bone.
  rightThumbProximal(
    rightThumbMetacarpal,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right thumb, tip bone.
  rightThumbDistal(
    rightThumbProximal,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right index finger, first bone.
  rightIndexProximal(
    rightHand,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right index finger, middle bone.
  rightIndexIntermediate(
    rightIndexProximal,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right index finger, tip bone.
  rightIndexDistal(
    rightIndexIntermediate,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right middle finger, first bone.
  rightMiddleProximal(
    rightHand,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right middle finger, middle bone.
  rightMiddleIntermediate(
    rightMiddleProximal,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right middle finger, tip bone.
  rightMiddleDistal(
    rightMiddleIntermediate,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right ring finger, first bone.
  rightRingProximal(
    rightHand,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right ring finger, middle bone.
  rightRingIntermediate(
    rightRingProximal,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right ring finger, tip bone.
  rightRingDistal(
    rightRingIntermediate,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right little finger, first bone.
  rightLittleProximal(
    rightHand,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right little finger, middle bone.
  rightLittleIntermediate(
    rightLittleProximal,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  ),

  /// Right little finger, tip bone.
  rightLittleDistal(
    rightLittleIntermediate,
    HumanoidBodyPart.rightHand,
    side: HumanoidSide.right,
  );

  const HumanoidBone(
    this.parent,
    this.part, {
    bool required = false,
    this.side = HumanoidSide.center,
  }) : isRequired = required;

  /// The bone it hangs from in the full set; null for [hips].
  final HumanoidBone? parent;

  /// The part of the body it belongs to.
  final HumanoidBodyPart part;

  /// Whether every humanoid rig must map it.
  final bool isRequired;

  /// Which side of the body it is on.
  final HumanoidSide side;

  /// Its name in a rig file: the VRM name (`leftUpperArm`).
  String get key => name;

  /// The bone called [key], or null.
  static HumanoidBone? fromKey(String key) => _byKey[key];

  static final Map<String, HumanoidBone> _byKey = {
    for (final b in values) b.name: b,
  };

  /// The bones every humanoid rig maps.
  static Iterable<HumanoidBone> get required =>
      values.where((b) => b.isRequired);

  /// The same bone on the other side; itself for one down the middle.
  HumanoidBone get mirror {
    if (side == HumanoidSide.center) return this;
    final from = side == HumanoidSide.left ? 'left' : 'right';
    final to = side == HumanoidSide.left ? 'right' : 'left';
    return _byKey[to + name.substring(from.length)]!;
  }

  /// Whether it is a finger bone.
  bool get isFinger =>
      part == HumanoidBodyPart.leftHand && this != leftHand ||
      part == HumanoidBodyPart.rightHand && this != rightHand;

  /// Whether [ancestor] is above it in the full set.
  bool isBelow(HumanoidBone ancestor) {
    for (var b = parent; b != null; b = b.parent) {
      if (b == ancestor) return true;
    }
    return false;
  }
}
