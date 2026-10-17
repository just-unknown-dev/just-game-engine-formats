// The material file (`*.material.json`): written with only what differs
// from the defaults, read back the same, checked for what is wrong, and
// refused when broken or newer than this reads.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('a default material is just its version', () {
    expect(const MaterialFile().toJson(), {'formatVersion': 1});
    expect(MaterialFile.parse('{}'), const MaterialFile(), reason: 'no version reads as 1');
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
    expect(file.paths, ['assets/textures/bricks.png', 'assets/textures/bricks_n.png']);
    expect(file.encode(), endsWith('}\n'));
  });

  test('a layered one names its layers', () {
    const file = MaterialFile(
      kind: MaterialKind.layered,
      layers: ['assets/materials/grass.material.json', 'assets/materials/rock.material.json'],
    );
    expect(MaterialFile.parse(file.encode()).layers, file.layers);
    expect(file.validate(), isEmpty);
  });

  test('what is wrong, said plainly', () {
    const file = MaterialFile(
      roughness: 2,
      tilingX: 0,
      kind: MaterialKind.layered,
      layers: ['a.png', 'b.material.json', 'c.material.json', 'd.material.json', 'e.material.json'],
    );
    final problems = file.validate();
    expect(problems, hasLength(4));
    expect(problems.first, contains('"roughness" is 2.0'));
    expect(problems, contains(contains('at most 4')));
    expect(problems, contains(contains('"a.png" is not a .material.json')));
    expect(const MaterialFile(kind: MaterialKind.layered).validate(), [contains('has none')]);
  });

  test('broken or newer files are refused, not misread', () {
    expect(() => MaterialFile.parse('not json'), throwsFormatException);
    expect(() => MaterialFile.parse('[1]'), throwsFormatException);
    expect(() => MaterialFile.parse('{"kind": "glass"}'), throwsFormatException);
    expect(() => MaterialFile.parse('{"roughness": "very"}'), throwsFormatException);
    expect(
      () => MaterialFile.parse('{"formatVersion": 2}'),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
  });

  test('knows its files by their ending', () {
    expect(MaterialFile.isMaterialPath('assets/materials/Stone.MATERIAL.json'), isTrue);
    expect(MaterialFile.isMaterialPath('assets/materials/stone.json'), isFalse);
  });
}
