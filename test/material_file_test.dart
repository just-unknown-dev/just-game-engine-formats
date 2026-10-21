// The material file (`*.material.json`): written with only what differs
// from the defaults, read back the same, checked for what is wrong, and
// refused when broken or newer than this reads.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('a default material is just its version', () {
    expect(const MaterialFile().toJson(), {'formatVersion': 1});
    expect(
      MaterialFile.parse('{}'),
      const MaterialFile(),
      reason: 'no version reads as 1',
    );
  });

  test('written and read back the same', () {
    const file = MaterialFile(
      color: 0xFF336699,
      metallic: 1,
      roughness: 0.3,
      emission: 0xFFFFAA00,
      emissionStrength: 4,
      opacity: 0.5,
      unlit: true,
      doubleSided: true,
      colorMap: 'assets/textures/bricks.png',
      normalMap: 'assets/textures/bricks_n.png',
      tilingX: 2,
      tilingY: 3,
      uv: MaterialUv.world,
    );
    final back = MaterialFile.parse(file.encode());
    expect(back, file);
    expect(back.toJson()['tiling'], [2, 3]);
    expect(file.paths, [
      'assets/textures/bricks.png',
      'assets/textures/bricks_n.png',
    ]);
    expect(file.encode(), endsWith('}\n'));
  });

  test('a layered one names its layers', () {
    const file = MaterialFile(
      kind: MaterialKind.layered,
      layers: [
        'assets/materials/grass.material.json',
        'assets/materials/rock.material.json',
      ],
    );
    expect(MaterialFile.parse(file.encode()).layers, file.layers);
    expect(file.validate(), isEmpty);
  });

  test('what is wrong, said plainly', () {
    const file = MaterialFile(
      roughness: 2,
      tilingX: 0,
      kind: MaterialKind.layered,
      layers: [
        'a.png',
        'b.material.json',
        'c.material.json',
        'd.material.json',
        'e.material.json',
      ],
    );
    final problems = file.validate();
    expect(problems, hasLength(4));
    expect(problems.first, contains('"roughness" is 2;'));
    expect(problems, contains(contains('at most 4')));
    expect(problems, contains(contains('"a.png" is not a .material.json')));
    expect(const MaterialFile(kind: MaterialKind.layered).validate(), [
      contains('has none'),
    ]);
  });

  test('broken or newer files are refused, not misread', () {
    expect(() => MaterialFile.parse('not json'), throwsFormatException);
    expect(() => MaterialFile.parse('[1]'), throwsFormatException);
    expect(
      () => MaterialFile.parse('{"kind": "glass"}'),
      throwsFormatException,
    );
    expect(
      () => MaterialFile.parse('{"roughness": "very"}'),
      throwsFormatException,
    );
    expect(
      () => MaterialFile.parse('{"formatVersion": 2}'),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
  });

  test('transparency, occlusion and moving the maps', () {
    const file = MaterialFile(
      alpha: MaterialAlpha.cutout,
      alphaCutoff: 0.3,
      occlusionStrength: 0.6,
      offsetX: 0.25,
      offsetY: -0.5,
      rotation: 45,
    );
    final json = file.toJson();
    expect(json['alpha'], 'cutout');
    expect(json['offset'], [0.25, -0.5]);
    expect(json['rotation'], 45);
    expect(MaterialFile.parse(file.encode()), file);
    expect(file.validate(), isEmpty);
    expect(const MaterialFile(opacity: 0.5).validate(), [
      contains('only counts when it blends'),
    ]);
    expect(
      const MaterialFile(alpha: MaterialAlpha.blend, opacity: 0.5).validate(),
      isEmpty,
    );
    expect(const MaterialFile(alphaCutoff: 2).validate(), [
      contains('"alphaCutoff" is 2;'),
    ]);
    expect(() => MaterialFile.parse('{"offset": [1]}'), throwsFormatException);
  });

  group('a variant', () {
    const parent = MaterialFile(color: 0xFF336699, roughness: 0.2, metallic: 1);

    test('keeps only what it overrides, even a default', () {
      final variant = MaterialFile.parse(
        '{"parent": "assets/materials/rock.material.json", "color": 4278255360, "roughness": 0.75}',
      );
      expect(variant.isVariant, isTrue);
      expect(variant.overrides, {'color', 'roughness'});
      expect(variant.toJson(), {
        'formatVersion': 1,
        'parent': 'assets/materials/rock.material.json',
        'color': 4278255360,
        'roughness': 0.75,
      });
      expect(MaterialFile.parse(variant.encode()), variant);
      expect(variant.paths, ['assets/materials/rock.material.json']);
    });

    test('is its parent with its own keys on top', () {
      final variant = MaterialFile.parse(
        '{"parent": "rock.material.json", "color": 4278255360, "roughness": 0.75}',
      );
      final resolved = variant.resolve(parent);
      expect(resolved.isVariant, isFalse);
      expect(resolved.color, 0xFF00FF00);
      expect(resolved.roughness, 0.75, reason: 'overridden with the default');
      expect(resolved.metallic, 1, reason: "the parent's");
      expect(
        const MaterialFile(color: 1).resolve(parent).color,
        1,
        reason: 'not a variant: as it is',
      );
    });

    test('an edit becomes an override; reverting one shows the parent', () {
      final variant = MaterialFile.parse('{"parent": "rock.material.json"}');
      final edited = variant.withEdit(
        variant.copyWith(metallic: 0.5, tilingX: 4),
      );
      expect(edited.overrides, {'metallic', 'tiling'});
      expect(edited.resolve(parent).metallic, 0.5);
      final reverted = edited.withoutOverride('metallic');
      expect(reverted.resolve(parent).metallic, 1);
      expect(reverted.overrides, {'tiling'});
      expect(
        const MaterialFile(
          color: 2,
        ).withEdit(const MaterialFile(color: 3)).overrides,
        isEmpty,
        reason: 'not a variant: nothing to override',
      );
    });

    test(
      'an edit of what is shown keeps even a value equal to the default',
      () {
        final variant = MaterialFile.parse('{"parent": "rock.material.json"}');
        final shown = variant.resolve(parent);
        // The parent is fully metal; the file's own default is 0.
        final edited = variant.withEdit(
          shown.copyWith(metallic: 0),
          shown: shown,
        );
        expect(edited.isVariant, isTrue);
        expect(edited.overrides, {'metallic'});
        expect(edited.resolve(parent).metallic, 0);
        expect(
          MaterialFile.parse(edited.encode()).resolve(parent).metallic,
          0,
          reason: 'saved as its own',
        );
      },
    );

    test('checks its parent and keys', () {
      const bad = MaterialFile(parent: 'rock.png', overrides: {'colour'});
      expect(bad.validate(), [
        contains('"rock.png" is not a .material.json'),
        contains('"colour"'),
      ]);
    });
  });

  test("an entity's values laid on top, only the ones a game may change", () {
    const file = MaterialFile(
      color: 0xFF336699,
      colorMap: 'assets/textures/a.png',
    );
    final over = file.withValues({
      'color': 0xFFFF0000,
      'emissionStrength': 3,
      'tiling': [2, 4],
      'colorMap': 'assets/textures/b.png', // a map: not animatable
      'roughness': 'smooth', // the wrong type
      'sparkle': 1, // no such key
    });
    expect(over.color, 0xFFFF0000);
    expect(over.emissionStrength, 3);
    expect((over.tilingX, over.tilingY), (2.0, 4.0));
    expect(over.colorMap, 'assets/textures/a.png');
    expect(over.roughness, 0.75);
    expect(identical(file.withValues(const {}), file), isTrue);
    final part = file.withValues({
      'tiling#1': 5,
      'offset#0': 0.5,
      'tiling#2': 9,
    });
    expect((part.tilingX, part.tilingY, part.offsetX), (1.0, 5.0, 0.5));
    expect(
      MaterialFile.animatableKeys.every(MaterialFile.keys.contains),
      isTrue,
    );
  });

  test('knows its files by their ending', () {
    expect(
      MaterialFile.isMaterialPath('assets/materials/Stone.MATERIAL.json'),
      isTrue,
    );
    expect(MaterialFile.isMaterialPath('assets/materials/stone.json'), isFalse);
  });
}
