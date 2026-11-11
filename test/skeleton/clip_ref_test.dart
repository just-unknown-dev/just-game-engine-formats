// Clip references (`[source#]clip[~mirror]`): read and written back, a `#`
// in a clip's own name, mirroring.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('a plain name is a clip of the entity\'s own model', () {
    final r = ClipRef.parse('walk');
    expect(
      (r.clip, r.source, r.mirrored, r.isExternal),
      ('walk', '', false, false),
    );
    expect(r.key, 'walk');
  });

  test('a model path before # is a source', () {
    for (final path in [
      'assets/anims/locomotion.glb',
      'assets/Anims/Hero.GLTF',
      'assets/models/hero.glb.jmodel',
    ]) {
      final r = ClipRef.parse('$path#Run Fast');
      expect(r.source, path);
      expect(r.clip, 'Run Fast');
      expect(r.isExternal, isTrue);
      expect(r.key, '$path#Run Fast');
      expect(ClipRef.isExternalKey(r.key), isTrue);
    }
  });

  test('a # that does not follow a model path is part of the name', () {
    expect(ClipRef.parse('attack#2').clip, 'attack#2');
    expect(ClipRef.parse('attack#2').isExternal, isFalse);
    expect(ClipRef.parse('.glb#x').source, '', reason: 'no file name');
    final r = ClipRef.parse('a.glb#combo#2');
    expect((r.source, r.clip), ('a.glb', 'combo#2'));
  });

  test('~mirror marks a mirrored clip', () {
    final r = ClipRef.parse('a.glb#punch~mirror');
    expect((r.source, r.clip, r.mirrored), ('a.glb', 'punch', true));
    expect(r.key, 'a.glb#punch~mirror');
    expect(r.unmirrored.key, 'a.glb#punch');
    expect(r.unmirrored.withMirrored(true), r);
    expect(ClipRef.parse('punch~mirror').clip, 'punch');
  });

  test('equal by value', () {
    expect(ClipRef.parse('a.glb#x'), const ClipRef('x', source: 'a.glb'));
    expect(
      ClipRef.parse('a.glb#x').hashCode,
      const ClipRef('x', source: 'a.glb').hashCode,
    );
    expect(ClipRef.parse('x'), isNot(ClipRef.parse('x~mirror')));
  });
}
