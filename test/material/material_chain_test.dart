// Variants: a material naming a parent, which may name its own, laid one
// over another; a parent missing or a loop said plainly, never a crash.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  group('3-D', () {
    final files = <String, Material3DFile>{
      'stone.material.json': const Material3DFile(
        color: 0xFF808080,
        roughness: 0.9,
        metallic: 0.1,
      ),
      'rock.material.json': Material3DFile.parse(
        '{"parent": "stone.material.json", "roughness": 0.6}',
      ),
      'mossy.material.json': Material3DFile.parse(
        '{"parent": "rock.material.json", "color": 4278222848}',
      ),
    };

    test('each file over its parent, down to the root', () {
      final r = MaterialChain.resolve3D('mossy.material.json', (p) => files[p]);
      expect(r.problems, isEmpty);
      expect(r.chain, [
        'mossy.material.json',
        'rock.material.json',
        'stone.material.json',
      ]);
      expect(r.value.isVariant, isFalse);
      expect(r.value.color, 0xFF008000, reason: "mossy's");
      expect(r.value.roughness, 0.6, reason: "rock's");
      expect(r.value.metallic, 0.1, reason: "stone's");
    });

    test('a plain material is itself', () {
      final r = MaterialChain.resolve3D('stone.material.json', (p) => files[p]);
      expect(r.value, files['stone.material.json']);
      expect(r.chain, ['stone.material.json']);
    });

    test('a missing parent: what there is, over the defaults', () {
      final r = MaterialChain.resolve3D(
        'rock.material.json',
        (p) => p == 'rock.material.json' ? files[p] : null,
      );
      expect(r.problems, [contains('parent "stone.material.json" is missing')]);
      expect(r.value.roughness, 0.6);
      expect(r.value.metallic, 0, reason: 'the default');
      expect(r.value.isVariant, isFalse);
    });

    test('a loop is found, not followed for ever', () {
      final loop = {
        'a.material.json': Material3DFile.parse(
          '{"parent": "b.material.json", "color": 1}',
        ),
        'b.material.json': Material3DFile.parse(
          '{"parent": "a.material.json", "metallic": 1}',
        ),
      };
      final r = MaterialChain.resolve3D('a.material.json', (p) => loop[p]);
      expect(r.problems, [
        contains('loop: a.material.json → b.material.json → a.material.json'),
      ]);
      expect(r.value.color, 1);
      expect(r.value.metallic, 1);
    });

    test('a chain too long to be real stops', () {
      Material3DFile? read(String p) {
        final n = int.parse(p.split('.').first);
        return Material3DFile.parse('{"parent": "${n + 1}.material.json"}');
      }

      final r = MaterialChain.resolve3D('0.material.json', read);
      // The asked-for file and maxDepth parents; the next is not read.
      expect(r.chain, hasLength(MaterialChain.maxDepth + 1));
      expect(r.problems, [
        contains('more than ${MaterialChain.maxDepth} parents'),
      ]);
    });

    test('exactly maxDepth parents resolve, with nothing wrong', () {
      Material3DFile? read(String p) {
        final n = int.parse(p.split('.').first);
        return Material3DFile.parse(
          n == MaterialChain.maxDepth
              ? '{"metallic": 0.25}'
              : '{"parent": "${n + 1}.material.json"}',
        );
      }

      final r = MaterialChain.resolve3D('0.material.json', read);
      expect(r.chain, hasLength(MaterialChain.maxDepth + 1));
      expect(r.problems, isEmpty);
      expect(r.value.metallic, 0.25, reason: 'the root, under them all');
    });

    test('a file that cannot be read at all is an error', () {
      expect(
        () => MaterialChain.resolve3D('gone.material.json', (_) => null),
        throwsStateError,
      );
    });
  });

  test('2-D: the same, with effects and values', () {
    final files = <String, Material2DFile>{
      'hero.material2d.json': Material2DFile.parse(
        '{"outline": {"width": 2}, "flash": {}}',
      ),
      'hero_red.material2d.json': Material2DFile.parse(
        '{"parent": "hero.material2d.json", "outline": {"color": 4294901760}, "flash": false}',
      ),
    };
    final r = MaterialChain.resolve2D(
      'hero_red.material2d.json',
      (p) => files[p],
    );
    expect(r.problems, isEmpty);
    expect(r.value.isOn('outline'), isTrue);
    expect(r.value.isOn('flash'), isFalse);
    expect(r.value.number('outline.width'), 2);
    expect(r.value.color('outline.color'), 0xFFFF0000);
  });
}
