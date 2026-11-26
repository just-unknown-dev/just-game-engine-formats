// copyWith on every part of a particle effect file: what is given is
// replaced, everything else kept; keys put in time order; a light cleared.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  const emitter = ParticleEmitterSpec(
    name: 'sparks',
    duration: 0.1,
    loop: true,
    delay: ParticleRange(0.1, 0.2),
    maxParticles: 40,
    space: ParticleSpace.local,
    rate: ParticleRange(20),
    rateOverDistance: 3,
    bursts: [ParticleBurst(count: ParticleRange(8, 14))],
    shape: ParticleShapeSpec(kind: ParticleShapeKind.cone, angle: 40),
    lifetime: ParticleRange(0.2, 0.5),
    speed: ParticleRange(4, 9),
    size: ParticleRange(0.01, 0.02),
    aspect: ParticleRange(2),
    rotation: ParticleRange(0, 360),
    spin: ParticleRange(-90, 90),
    color: ParticleGradient([(0, 0xFFFFE0A0), (1, 0xFFFF8A30)]),
    intensity: ParticleRange(6),
    colorOverLife: ParticleGradient([(0, 0xFFFFFFFF), (1, 0x00FFFFFF)]),
    sizeOverLife: ParticleCurve.fadeOut,
    speedOverLife: ParticleCurve([(0, 1), (1, 0.2)]),
    gravity: ParticleRange(1),
    drag: 1.5,
    force: (0, 0, 1),
    inheritVelocity: 0.5,
    noise: ParticleNoiseSpec(strength: 2),
    collision: ParticleCollisionSpec(mode: ParticleCollisionMode.surface),
    subEmitters: [ParticleSubEmitterSpec(emitter: 'embers')],
    render: ParticleRenderSpec(sprite: 'spark'),
    minQuality: ParticleQualityLevel.medium,
  );

  test('nothing given: the same', () {
    final file = const ParticleEffectFile(
      emitters: [emitter],
      light: ParticleLightSpec(),
      cullDistance: 40,
    );
    expect(file.copyWith(), file);
    expect(
      ParticleEffectFile(emitters: [emitter.copyWith()]),
      const ParticleEffectFile(emitters: [emitter]),
    );
  });

  test('an emitter: what is given replaced, the rest kept', () {
    final changed = emitter.copyWith(
      name: 'embers2',
      enabled: false,
      maxParticles: 7,
      lifetime: const ParticleRange(1, 2),
      minQuality: ParticleQualityLevel.high,
    );
    expect(changed.name, 'embers2');
    expect(changed.enabled, isFalse);
    expect(changed.maxParticles, 7);
    expect(changed.lifetime, const ParticleRange(1, 2));
    expect(changed.minQuality, ParticleQualityLevel.high);
    // Kept.
    final kept = changed.toJson()
      ..remove('name')
      ..remove('enabled')
      ..remove('maxParticles')
      ..remove('lifetime')
      ..remove('minQuality');
    final was = emitter.toJson()
      ..remove('name')
      ..remove('maxParticles')
      ..remove('lifetime')
      ..remove('minQuality');
    expect(kept, was);
  });

  test('each part', () {
    expect(
      const ParticleRange(1, 3).copyWith(max: 5),
      const ParticleRange(1, 5),
    );
    expect(
      const ParticleRange(1, 3).copyWith(min: 0),
      const ParticleRange(0, 3),
    );

    final shape = const ParticleShapeSpec(
      kind: ParticleShapeKind.box,
      size: (1, 2, 3),
    ).copyWith(radius: 2, offset: (0, 1, 0));
    expect(shape.kind, ParticleShapeKind.box);
    expect(shape.size, (1, 2, 3));
    expect(shape.radius, 2);
    expect(shape.offset, (0, 1, 0));

    final burst = const ParticleBurst(time: 0.2).copyWith(cycles: 3);
    expect((burst.time, burst.cycles), (0.2, 3));

    final noise = const ParticleNoiseSpec(strength: 1).copyWith(scroll: 2);
    expect((noise.strength, noise.scroll), (1, 2));

    final collision = const ParticleCollisionSpec(
      bounce: 0.6,
    ).copyWith(mode: ParticleCollisionMode.ground);
    expect(
      (collision.mode, collision.bounce),
      (ParticleCollisionMode.ground, 0.6),
    );

    final sub = const ParticleSubEmitterSpec(
      emitter: 'a',
      probability: 0.5,
    ).copyWith(emitter: 'b', inheritColor: true);
    expect((sub.emitter, sub.probability, sub.inheritColor), ('b', 0.5, true));

    final sheet = const ParticleSheetSpec(columns: 4).copyWith(rows: 2);
    expect((sheet.columns, sheet.rows, sheet.frameCount), (4, 2, 8));

    final render = const ParticleRenderSpec(
      blend: ParticleBlend.alpha,
    ).copyWith(sprite: 'smoke', sheet: sheet);
    expect(render.blend, ParticleBlend.alpha);
    expect(render.sprite, 'smoke');
    expect(render.sheet.rows, 2);

    final light = const ParticleLightSpec(range: 7).copyWith(intensity: 3);
    expect((light.range, light.intensity), (7, 3));
  });

  test('keys are put in time order', () {
    final curve = ParticleCurve.one.copyWith(keys: [(1, 0), (0, 1), (0.5, 2)]);
    expect(curve.keys, [(0.0, 1.0), (0.5, 2.0), (1.0, 0.0)]);
    expect(ParticleCurve.fadeOut.copyWith().keys, ParticleCurve.fadeOut.keys);

    final gradient = ParticleGradient.white.copyWith(
      keys: [(1, 0xFF000000), (0, 0xFFFFFFFF)],
    );
    expect(gradient.keys, [(0.0, 0xFFFFFFFF), (1.0, 0xFF000000)]);
  });

  test('a light is kept, replaced or cleared', () {
    const file = ParticleEffectFile(light: ParticleLightSpec(intensity: 4));
    expect(file.copyWith(cullDistance: 10).light!.intensity, 4);
    expect(
      file
          .copyWith(light: const ParticleLightSpec(intensity: 9))
          .light!
          .intensity,
      9,
    );
    expect(file.copyWith(clearLight: true).light, isNull);
    // A copy reads back as it was written.
    final copy = file.copyWith(emitters: [emitter], cullDistance: 12);
    expect(ParticleEffectFile.parse(copy.encode()), copy);
  });
}
