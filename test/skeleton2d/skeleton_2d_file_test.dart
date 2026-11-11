// 2-D skeletons (`.skeleton2d.json`): a small character read back as
// written, defaults left out; keys in their three shapes; what it needs
// checked; newer files refused; a bendable mesh and a hitbox read back,
// their faults found.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

const _goblin = Skeleton2DFile(
  atlas: 'assets/sprites/goblin.jsprite',
  bones: [
    Bone2D(name: 'root'),
    Bone2D(name: 'hips', parent: 'root', y: -40, length: 20),
    Bone2D(name: 'torso', parent: 'hips', y: -20, rotation: 90, length: 30),
    Bone2D(name: 'head', parent: 'torso', x: 30, length: 24),
    Bone2D(name: 'thigh', parent: 'hips', rotation: -90, length: 20),
    Bone2D(name: 'shin', parent: 'thigh', x: 20, length: 20),
    Bone2D(name: 'foot target', parent: 'root'),
  ],
  slots: [
    Slot2D(name: 'leg', bone: 'shin', attachment: 'leg'),
    Slot2D(name: 'body', bone: 'torso', attachment: 'body'),
    Slot2D(
      name: 'glow',
      bone: 'head',
      color: 0x80FFE082,
      blend: Slot2DBlend.additive,
    ),
  ],
  skins: [
    Skin2D(
      name: 'default',
      attachments: {
        'body': {
          'body': Attachment2D(image: 'body', x: 12, width: 40, height: 56),
        },
        'leg': {'leg': Attachment2D(image: 'leg', rotation: 90)},
      },
    ),
  ],
  groups: {
    'upper': ['torso', 'head'],
  },
  ik: [
    Ik2DConstraint(
      name: 'leg',
      bones: ['thigh', 'shin'],
      target: 'foot target',
      bendPositive: false,
    ),
  ],
  mirror: {'thigh': 'thigh'},
  clips: {
    'walk': Clip2D(
      name: 'walk',
      duration: 0.8,
      bones: {
        'thigh': {
          'rotate': [
            Key2D(0, -20),
            Key2D(0.4, 20, curve: Key2DCurve.bezier, c1x: 0.3, c2y: 0.9),
            Key2D(0.8, -20),
          ],
        },
      },
      attachments: {
        'body': [(0.0, 'body'), (0.4, '')],
      },
      colors: {
        'glow': [(0.0, 0x00FFFFFF), (0.4, 0xFFFFFFFF)],
      },
      ik: {
        'leg': [Key2D(0, 1, curve: Key2DCurve.stepped)],
      },
      events: [(0.4, 'step')],
    ),
  },
);

void main() {
  test('read back as written, defaults left out', () {
    final back = Skeleton2DFile.parse(_goblin.encode());
    expect(back.encode(), _goblin.encode());
    expect(back.bones, hasLength(7));
    expect(back.boneNamed('shin')!.parent, 'thigh');
    expect(back.slots[2].blend, Slot2DBlend.additive);
    expect(back.skins.single.attachments['body']!['body']!.width, 40);
    expect(back.ik.single.bendPositive, isFalse);
    final walk = back.clips['walk']!;
    expect(walk.bones['thigh']!['rotate']![1].curve, Key2DCurve.bezier);
    expect(walk.attachments['body']!.last, (0.4, ''));
    expect(walk.events.single, (0.4, 'step'));
    expect(const Bone2D(name: 'a').toJson(), {'name': 'a'});
    expect(const Skeleton2DFile().toJson(), {
      'version': 1,
      'bones': <Object>[],
      'slots': <Object>[],
    });
  });

  test('keys in their three shapes', () {
    expect(Key2D.fromJson([0, 1]).curve, Key2DCurve.linear);
    expect(Key2D.fromJson([0, 1, 'stepped']).curve, Key2DCurve.stepped);
    final b = Key2D.fromJson([0.5, 2, 0.1, 0.2, 0.3, 0.4]);
    expect((b.curve, b.c1x, b.c2y), (Key2DCurve.bezier, 0.1, 0.4));
    expect(b.toJson(), [0.5, 2.0, 0.1, 0.2, 0.3, 0.4]);
    expect(() => Key2D.fromJson([1]), throwsFormatException);
  });

  test('says what is wrong', () {
    expect(_goblin.validate(), isEmpty);
    const bad = Skeleton2DFile(
      bones: [
        Bone2D(name: 'a', parent: 'b'),
        Bone2D(name: 'b'),
        Bone2D(name: 'b'),
      ],
      slots: [Slot2D(name: 's', bone: 'nope')],
      ik: [Ik2DConstraint(name: 'k', bones: [], target: 'x')],
      groups: {
        'g': ['y'],
      },
      clips: {
        'c': Clip2D(
          name: 'c',
          bones: {'z': {}},
          colors: {
            'q': [(0.0, 0)],
          },
        ),
      },
    );
    expect(bad.validate(), [
      'Bone "a" comes before its parent "b".',
      'Two bones are called "b".',
      'Slot "s" is on "nope", which is no bone.',
      'IK "k" turns one bone or two.',
      'IK "k" names "x", which is no bone.',
      'Group "g" names "y", which is no bone.',
      'Clip "c" keys "z", which is no bone.',
      'Clip "c" keys slot "q", which is none.',
    ]);
  });

  test('newer files are refused; it is known by its name', () {
    expect(
      () => Skeleton2DFile.fromJson({'version': 2}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
    expect(() => Skeleton2DFile.parse('[]'), throwsFormatException);
    expect(Skeleton2DFile.isSkeleton('a/Goblin.SKELETON2D.json'), isTrue);
  });

  test('a mesh held by bones and a hitbox read back; their faults found', () {
    const arm = Attachment2D(
      kind: Attachment2DKind.mesh,
      image: 'arm',
      uvs: [0, 0, 1, 0, 1, 1, 0, 1],
      triangles: [0, 1, 2, 0, 2, 3],
      hull: 4,
      weights: [
        [VertexWeight2D(bone: 'thigh', x: 0, y: -4, weight: 1)],
        [
          VertexWeight2D(bone: 'thigh', x: 20, y: -4, weight: 0.5),
          VertexWeight2D(bone: 'shin', x: 0, y: -4, weight: 0.5),
        ],
        [VertexWeight2D(bone: 'shin', x: 0, y: 4, weight: 1)],
        [VertexWeight2D(bone: 'thigh', x: 0, y: 4, weight: 1)],
      ],
    );
    const box = Attachment2D(
      kind: Attachment2DKind.box,
      vertices: [0, 0, 10, 0, 10, 10],
    );
    final file = _goblin.copyWith(
      skins: [
        Skin2D(
          name: 'default',
          attachments: {
            'leg': {'leg': arm, 'hit': box},
          },
        ),
      ],
    );
    final json = file.toJson();
    final leg = (json['skins'] as List).first['attachments']['leg'];
    expect(leg['leg']['type'], 'mesh');
    expect(leg['leg']['weights'][1], [
      'thigh',
      20.0,
      -4.0,
      0.5,
      'shin',
      0.0,
      -4.0,
      0.5,
    ]);
    expect(leg['hit'], {
      'type': 'box',
      'vertices': [0.0, 0.0, 10.0, 0.0, 10.0, 10.0],
    });
    final back = Skeleton2DFile.parse(file.encode());
    final a = back.skins.first.attachments['leg']!['leg']!;
    expect(a.isMesh && a.isWeighted, isTrue);
    expect(a.pointCount, 4);
    expect(a.weights[1], arm.weights[1]);
    expect(a.triangles, arm.triangles);
    expect(
      back.skins.first.attachments['leg']!['hit']!.kind,
      Attachment2DKind.box,
    );
    expect(back.validate(), isEmpty);
    expect(a.renameBone('shin', 'calf').weights[2].single.bone, 'calf');

    final broken = file.copyWith(
      skins: [
        Skin2D(
          name: 'default',
          attachments: {
            'leg': {
              'leg': arm.copyWith(
                uvs: const [0, 0],
                triangles: const [0, 1, 9],
                weights: const [
                  [VertexWeight2D(bone: 'tail', x: 0, y: 0, weight: 1)],
                  [VertexWeight2D(bone: 'shin', x: 0, y: 0, weight: 0.4)],
                  [],
                ],
              ),
            },
            'cape': {'cape': Attachment2D(image: 'cape')},
          },
        ),
      ],
    );
    final problems = broken.validate().join('\n');
    expect(problems, contains('places 1 points on its picture, not its 3'));
    expect(problems, contains('a triangle naming no point'));
    expect(problems, contains('"tail", which is no bone'));
    expect(problems, contains("point 1's weights add up to 0.40"));
    expect(problems, contains('point 2 is held by no bone'));
    expect(problems, contains('slot "cape", which is none'));
  });

  test('a flip-book and a keyed draw order read back', () {
    final file = _goblin.copyWith(
      skins: [
        const Skin2D(
          name: 'default',
          attachments: {
            'glow': {
              'flame': Attachment2D(sequence: ['f0', 'f1'], fps: 8),
            },
          },
        ),
      ],
      clips: {
        'reach': const Clip2D(
          name: 'reach',
          drawOrder: [
            (0.25, ['leg', 'glow']),
            (0.5, ['tail']),
          ],
        ),
      },
    );
    final json = file.toJson();
    expect(json['clips']['reach']['drawOrder'], [
      [
        0.25,
        ['leg', 'glow'],
      ],
      [
        0.5,
        ['tail'],
      ],
    ]);
    final back = Skeleton2DFile.parse(file.encode());
    final flame = back.skins.first.attachments['glow']!['flame']!;
    expect(flame.sequence, ['f0', 'f1']);
    expect(flame.fps, 8);
    expect(flame.imageAt(0.2), 'f1');
    expect(back.clips['reach']!.drawOrder.first.$2, ['leg', 'glow']);
    expect(
      back.validate(),
      contains('Clip "reach" keys slot "tail", which is none.'),
    );
    final renamed = back.clips['reach']!.copyWith(name: 'grab');
    expect(renamed.drawOrder, back.clips['reach']!.drawOrder);
  });
}
