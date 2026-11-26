// Decal files: read back as written, only what differs from the defaults
// saved, copyWith, validate, and a newer format or a broken file refused.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  const hole = DecalFile(
    sprite: 'bulletHoleMetal',
    size: (0.05, 0.07),
    rotation: (0, 90),
    color: 0xFFDDDDDD,
    roughness: 0.3,
    lifetime: 30,
    fadeOut: 2,
    angleFade: (50, 70),
    onMoving: false,
    projected: true,
  );

  test('read back as written', () {
    final again = DecalFile.parse(hole.encode());
    expect(again, hole);
    expect(again.size, (0.05, 0.07));
    expect(again.onMoving, isFalse);
    expect(again.projected, isTrue);
    expect(hole.toJson()['projected'], isTrue);
    expect(
      hole.copyWith(projected: false).toJson(),
      isNot(contains('projected')),
    );
  });

  test('only what differs from the defaults is saved', () {
    expect(const DecalFile().toJson(), {'formatVersion': 1});
    final json = hole.toJson();
    expect(json['color'], '#FFDDDDDD');
    expect(json['size'], [0.05, 0.07]);
    expect(json.containsKey('depth'), isFalse);
    expect(DecalFile.fromJson({'size': 0.2}).size, (0.2, 0.2));
  });

  test('copyWith changes only what it is given', () {
    final bigger = hole.copyWith(size: (0.1, 0.2), opacity: 0.5);
    expect(bigger.size, (0.1, 0.2));
    expect(bigger.opacity, 0.5);
    expect(bigger.sprite, 'bulletHoleMetal');
    expect(bigger.lifetime, 30);
  });

  test('validate finds what is wrong', () {
    expect(hole.validate(), isEmpty);
    expect(
      const DecalFile(
        size: (0.2, 0.1),
        depth: 0,
        angleFade: (80, 10),
      ).validate(),
      hasLength(3),
    );
  });

  test('a newer format, or a broken file, is refused', () {
    expect(
      () => DecalFile.fromJson({'formatVersion': 2}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
    expect(() => DecalFile.fromJson({'depth': 'deep'}), throwsFormatException);
    expect(() => DecalFile.parse('[]'), throwsFormatException);
    expect(DecalFile.isDecalPath('fx/Hole.Decal.json'), isTrue);
  });
}
