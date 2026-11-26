// The particle extras in the file: trails, mesh particles, world collision
// and soft particles — read back as written, only what differs from the
// defaults saved, cleared by copyWith, counted in how long an effect plays,
// and world collision in an effect's own space reported.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  const tracer = ParticleEmitterSpec(
    name: 'tracer',
    duration: 0.01,
    lifetime: ParticleRange(0.4),
    speed: ParticleRange(300),
    collision: ParticleCollisionSpec(
      mode: ParticleCollisionMode.world,
      bounce: 0,
      lifeLoss: 1,
      layers: 0x0005,
    ),
    render: ParticleRenderSpec(sprite: 'spark', softness: 0.25),
    trail: ParticleTrailSpec(
      lifetime: 0.12,
      minDistance: 0.5,
      maxPoints: 24,
      width: ParticleCurve([(0, 1), (1, 0.2)]),
      color: ParticleGradient([(0, 0xFFFFFFFF), (1, 0x00FF8030)]),
      sprite: 'spark',
      drawParticle: false,
    ),
  );
  const chunks = ParticleEmitterSpec(
    name: 'chunks',
    render: ParticleRenderSpec(
      mesh: ParticleMeshSpec(
        mesh: 'shard',
        color: 0xFF6A665F,
        metallic: 0.1,
        roughness: 0.9,
        castShadows: true,
        axis: (0, 1, 0),
      ),
    ),
  );
  const effect = ParticleEffectFile(emitters: [tracer, chunks]);

  test('read back as written', () {
    final again = ParticleEffectFile.parse(effect.encode());
    expect(again, effect);
    final t = again.emitters[0];
    expect(t.collision.mode, ParticleCollisionMode.world);
    expect(t.collision.layers, 0x0005);
    expect(t.render.softness, 0.25);
    expect(t.trail!.maxPoints, 24);
    expect(t.trail!.drawParticle, isFalse);
    expect(t.trail!.color.at(1), 0x00FF8030);
    final m = again.emitters[1].render.mesh!;
    expect(m.mesh, 'shard');
    expect(m.isBuiltIn, isTrue);
    expect(m.castShadows, isTrue);
    expect(m.axis, (0.0, 1.0, 0.0));
  });

  test('a default trail and mesh save as empty maps; none saves nothing', () {
    final json = const ParticleEmitterSpec(
      name: 'e',
      trail: ParticleTrailSpec(),
      render: ParticleRenderSpec(mesh: ParticleMeshSpec()),
    ).toJson();
    expect(json['trail'], <String, Object>{});
    expect(json['render'], {'mesh': <String, Object>{}});
    final plain = const ParticleEmitterSpec(name: 'e').toJson();
    expect(plain.containsKey('trail'), isFalse);
    expect(plain.containsKey('render'), isFalse);
    // Read back, an empty map is still a trail and a mesh.
    final again = ParticleEmitterSpec.read(json);
    expect(again.trail, const ParticleTrailSpec());
    expect(again.render.mesh, const ParticleMeshSpec());
  });

  test('copyWith clears a trail and a mesh', () {
    expect(tracer.copyWith(clearTrail: true).trail, isNull);
    expect(tracer.copyWith(drag: 2).trail, tracer.trail);
    final quads = chunks.render.copyWith(clearMesh: true);
    expect(quads.mesh, isNull);
    expect(chunks.render.copyWith(softness: 1).mesh, chunks.render.mesh);
    expect(
      tracer.trail!.copyWith(lifetime: 1).copyWith(lifetime: 0.12),
      tracer.trail,
    );
  });

  test('values out of range are kept in range', () {
    final t = ParticleTrailSpec.read({'maxPoints': 900, 'lifetime': -1});
    expect(t.maxPoints, 64);
    expect(t.lifetime, 0);
    expect(const ParticleTrailSpec(maxPoints: 1).points, 2);
    final r = ParticleRenderSpec.read({'softness': -3});
    expect(r.softness, 0);
    final c = ParticleCollisionSpec.read({'layers': 0x1FFFF});
    expect(c.layers, 0xFFFF);
  });

  test("a trail's fade counts in how long an effect plays", () {
    const e = ParticleEmitterSpec(
      name: 'e',
      duration: 0.5,
      lifetime: ParticleRange(1),
      trail: ParticleTrailSpec(lifetime: 0.25),
    );
    expect(const ParticleEffectFile(emitters: [e]).length, closeTo(1.75, 1e-9));
  });

  test('world collision in the effect\'s own space is reported', () {
    const local = ParticleEffectFile(
      emitters: [
        ParticleEmitterSpec(
          name: 'stuck',
          space: ParticleSpace.local,
          collision: ParticleCollisionSpec(mode: ParticleCollisionMode.world),
        ),
      ],
    );
    expect(local.validate().single, contains('world space'));
    expect(effect.validate(), isEmpty);
  });
}
