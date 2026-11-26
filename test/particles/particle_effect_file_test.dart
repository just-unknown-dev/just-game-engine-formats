// Particle effect files: read and written back the same, only what differs
// from the defaults saved; ranges, curves and gradients; how long an effect
// plays; what validate finds; a newer format refused.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  const spark = ParticleEmitterSpec(
    name: 'sparks',
    duration: 0.1,
    maxParticles: 40,
    bursts: [ParticleBurst(count: ParticleRange(8, 14))],
    shape: ParticleShapeSpec(kind: ParticleShapeKind.cone, angle: 40),
    lifetime: ParticleRange(0.2, 0.5),
    speed: ParticleRange(4, 9),
    size: ParticleRange(0.01, 0.02),
    color: ParticleGradient([(0, 0xFFFFE0A0), (1, 0xFFFF8A30)]),
    intensity: ParticleRange(6),
    colorOverLife: ParticleGradient([(0, 0xFFFFFFFF), (1, 0x00FFFFFF)]),
    sizeOverLife: ParticleCurve.fadeOut,
    gravity: ParticleRange(1),
    drag: 1.5,
    collision: ParticleCollisionSpec(
      mode: ParticleCollisionMode.surface,
      bounce: 0.4,
    ),
    subEmitters: [
      ParticleSubEmitterSpec(emitter: 'embers', count: ParticleRange(1, 2)),
    ],
    render: ParticleRenderSpec(
      sprite: 'spark',
      facing: ParticleFacing.stretched,
      speedScale: 0.03,
    ),
  );
  const embers = ParticleEmitterSpec(
    name: 'embers',
    triggeredOnly: true,
    minQuality: ParticleQualityLevel.high,
  );
  const effect = ParticleEffectFile(
    emitters: [spark, embers],
    light: ParticleLightSpec(intensity: 30, duration: 0.05),
  );

  test('read back as written', () {
    final again = ParticleEffectFile.parse(effect.encode());
    expect(again, effect);
    expect(again.emitters[0].bursts.single.count, const ParticleRange(8, 14));
    expect(again.emitters[0].render.facing, ParticleFacing.stretched);
    expect(again.emitters[1].minQuality, ParticleQualityLevel.high);
    expect(again.light!.intensity, 30);
  });

  test('only what differs from the defaults is saved', () {
    final json = const ParticleEffectFile(
      emitters: [ParticleEmitterSpec(name: 'plain')],
    ).toJson();
    expect(json, {
      'formatVersion': 1,
      'emitters': [
        {'name': 'plain'},
      ],
    });
    final e = effect.toJson()['emitters'] as List;
    final sparks = e[0] as Map;
    expect(sparks['size'], [0.01, 0.02]);
    expect(sparks['intensity'], 6.0);
    expect(sparks.containsKey('rotation'), isFalse);
    expect(sparks['color'], [
      [0.0, '#FFFFE0A0'],
      [1.0, '#FFFF8A30'],
    ]);
  });

  test('ranges, curves and gradients', () {
    expect(const ParticleRange(2, 4).at(0.5), 3);
    expect(ParticleRange.read(5, const ParticleRange(0)).isConstant, isTrue);
    expect(ParticleRange.read([1, 2], const ParticleRange(0)).max, 2);
    const curve = ParticleCurve([(0, 0), (0.5, 1), (1, 0)]);
    expect(curve.at(0.25), closeTo(0.5, 1e-9));
    expect(curve.at(2), 0);
    expect(ParticleCurve.read(3, ParticleCurve.one).at(0.7), 3);
    const fade = ParticleGradient([(0, 0xFF000000), (1, 0x00FFFFFF)]);
    expect(fade.at(0.5), 0x80808080);
    expect(
      ParticleGradient.read('#FF8800', ParticleGradient.white).at(0),
      0xFFFF8800,
    );
    expect(
      () => ParticleGradient.read('orange', ParticleGradient.white),
      throwsFormatException,
    );
  });

  test('how long it plays', () {
    // the sparks' last ends 0.6 s in; an ember it fires lives 1 s more
    expect(effect.length, closeTo(0.1 + 0.5 + 1, 1e-9));
    const looping = ParticleEffectFile(
      emitters: [ParticleEmitterSpec(loop: true)],
    );
    expect(looping.length, double.infinity);
  });

  test('validate finds what is wrong', () {
    expect(effect.validate(), isEmpty);
    const broken = ParticleEffectFile(
      emitters: [
        ParticleEmitterSpec(
          name: 'a',
          subEmitters: [
            ParticleSubEmitterSpec(emitter: 'b'),
            ParticleSubEmitterSpec(emitter: 'nobody'),
          ],
        ),
        ParticleEmitterSpec(name: 'b'),
        ParticleEmitterSpec(name: 'b'),
      ],
    );
    final problems = broken.validate();
    expect(problems, hasLength(3));
    expect(problems.join(' '), contains('Two emitters are called "b"'));
    expect(problems.join(' '), contains('triggered only'));
    expect(problems.join(' '), contains('"nobody"'));
  });

  test('a newer format, or a broken file, is refused', () {
    expect(
      () => ParticleEffectFile.fromJson({'formatVersion': 2}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
    expect(
      () => ParticleEffectFile.fromJson({
        'emitters': [
          {'name': 'x', 'size': 'big'},
        ],
      }),
      throwsFormatException,
    );
    expect(() => ParticleEffectFile.parse('[]'), throwsFormatException);
    expect(
      ParticleEffectFile.isParticleEffectPath('fx/Hit.Particles.json'),
      isTrue,
    );
  });
}
