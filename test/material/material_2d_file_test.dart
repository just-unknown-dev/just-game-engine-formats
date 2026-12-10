// The 2-D material file (`*.material2d.json`): effects switched on with
// their values, written with only what differs, read strictly, checked for
// what is wrong, and variants laid over their parents.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('a default material is just its version', () {
    expect(const Material2DFile().toJson(), {'formatVersion': 2});
    expect(Material2DFile.parse('{}'), const Material2DFile());
    expect(const Material2DFile().onEffects, isEmpty);
  });

  test('effects on, with only the values that differ written', () {
    final file = const Material2DFile()
        .withEffect('outline', true)
        .withValue('outline.width', 2.0)
        .withValue('outline.color', 0xFF000000) // the effect's own
        .withEffect('flash', true)
        .withEffect('wave', true)
        .withValue('wave.direction', 'vertical')
        .withEffect('gradientMap', true)
        .withValue('gradientMap.stops', <Object>[
          <Object>[0.0, 0xFF101040],
          <Object>[0.5, 0xFF8080FF],
          <Object>[1.0, 0xFFFFFFFF],
        ])
        .withEffect('paletteSwap', true)
        .withValue('paletteSwap.swaps', <Object>[
          <Object>[0xFFFF0000, 0xFF0000FF],
        ])
        .withEffect('normalMap', true)
        .withValue('normalMap.map', 'assets/sprites/hero_n.png')
        .withEffect('dropShadow', true)
        .withValue('dropShadow.offset', <double>[4, 6]);
    final json = file.toJson();
    expect(json['outline'], {'width': 2.0});
    expect(json['flash'], <String, Object>{});
    expect(json['wave'], {'direction': 'vertical'});
    expect(json.keys.toList(), [
      'formatVersion',
      'wave',
      'paletteSwap',
      'gradientMap',
      'flash',
      'normalMap',
      'outline',
      'dropShadow',
    ], reason: 'saved in the order they are applied');
    final back = Material2DFile.parse(file.encode());
    expect(back, file);
    expect(back.number('outline.width'), 2);
    expect(back.color('outline.color'), 0xFF000000);
    expect(back.number('flash.amount'), 0, reason: "the effect's own");
    expect(back.text('wave.direction'), 'vertical');
    expect(back.pair('dropShadow.offset'), (4.0, 6.0));
    expect(back.toggle('normalMap.directX'), isFalse, reason: 'green up');
    expect(
      Material2DFile.parse(
        '{"normalMap": {"map": "n.png", "directX": true}}',
      ).toggle('normalMap.directX'),
      isTrue,
    );
    expect(back.stops('gradientMap.stops'), [
      (0.0, 0xFF101040),
      (0.5, 0xFF8080FF),
      (1.0, 0xFFFFFFFF),
    ]);
    expect(back.swaps('paletteSwap.swaps'), [(0xFFFF0000, 0xFF0000FF)]);
    expect(back.paths, ['assets/sprites/hero_n.png']);
    expect(back.validate(), isEmpty);
    expect(back.onEffects.map((e) => e.id), [
      'wave',
      'paletteSwap',
      'gradientMap',
      'flash',
      'normalMap',
      'outline',
      'dropShadow',
    ]);
  });

  test('switched off, an effect and its values are not saved', () {
    final file = const Material2DFile()
        .withEffect('glow', true)
        .withValue('glow.radius', 9.0)
        .withEffect('glow', false);
    expect(file.toJson(), {'formatVersion': 2});
    expect(file.isOn('glow'), isFalse);
  });

  test('a screen material says so', () {
    final file = const Material2DFile(
      kind: Material2DKind.screen,
    ).withEffect('vignette', true);
    expect(file.toJson(), {
      'formatVersion': 2,
      'kind': 'screen',
      'vignette': <String, Object>{},
    });
    expect(Material2DFile.parse(file.encode()).kind, Material2DKind.screen);
  });

  test('read strictly: what it does not know is refused by name', () {
    void refused(String source, String why) => expect(
      () => Material2DFile.parse(source),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(why),
        ),
      ),
    );
    refused('nope', 'not JSON');
    refused('[]', 'JSON object');
    refused('{"kind": "world"}', '"kind" is "world"');
    refused('{"sparkle": {}}', '"sparkle" is no 2-D material effect');
    refused('{"outline": {"thickness": 2}}', 'Outline has no "thickness"');
    refused('{"outline": {"width": "wide"}}', 'should be a number');
    refused('{"outline": {"color": -1}}', 'should be a colour');
    refused('{"outline": 3}', 'or false');
    refused(
      '{"wave": {"direction": "diagonal"}}',
      'one of horizontal, vertical',
    );
    refused('{"dropShadow": {"offset": [1]}}', 'two numbers');
    refused('{"gradientMap": {"stops": [[0, 1, 2]]}}', 'rows of 2');
    expect(
      () => Material2DFile.parse('{"formatVersion": 3}'),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
  });

  test('what is wrong, said plainly', () {
    final file = Material2DFile.parse('''{
      "outline": {"width": 40},
      "dropShadow": {"offset": [100, 0]},
      "gradientMap": {"stops": [[0.6, 0], [0.2, 0], [1.5, 0]]},
      "normalMap": {"map": "assets/sprites/hero.txt"},
      "vignette": {}
    }''');
    final problems = file.validate();
    expect(
      problems,
      contains(contains('Outline width is 40; it goes from 0 to 16')),
    );
    expect(problems, contains(contains('Drop shadow offset has 100;')));
    expect(problems, contains(contains('out of order')));
    expect(problems, contains(contains('at 1.5')));
    expect(
      problems,
      contains(contains('"assets/sprites/hero.txt" is not an image')),
    );
    expect(
      problems,
      contains(contains('Vignette works on screen materials, not sprite ones')),
    );
    expect(const Material2DFile(values: {'outline.width': 'wide'}).validate(), [
      contains('wrong kind of value'),
    ], reason: 'never throws, even for a value set wrongly in code');
  });

  group('a variant', () {
    final parent = Material2DFile.parse(
      '{"outline": {"width": 2}, "flash": {}, "tint": {"color": 4286611584}}',
    );

    test('inherits what it does not mention, turns off what it says false', () {
      final variant = Material2DFile.parse(
        '{"parent": "hero.material2d.json", "outline": {"color": 4294901760}, "flash": false, "glow": {}}',
      );
      expect(variant.isVariant, isTrue);
      expect(variant.toJson()['flash'], false);
      expect(Material2DFile.parse(variant.encode()), variant);
      final resolved = variant.resolve(parent);
      expect(resolved.isVariant, isFalse);
      expect(resolved.onEffects.map((e) => e.id), ['tint', 'outline', 'glow']);
      expect(resolved.number('outline.width'), 2, reason: "the parent's");
      expect(resolved.color('outline.color'), 0xFFFF0000, reason: 'its own');
      expect(variant.paths, ['hero.material2d.json']);
    });

    test(
      'a value it sets switches its effect on; reverting shows the parent',
      () {
        final variant = const Material2DFile(
          parent: 'hero.material2d.json',
        ).withValue('glow.radius', 6.0);
        expect(variant.effects, {'glow': true});
        expect(variant.toJson()['glow'], {
          'radius': 6.0,
        }, reason: 'kept though it is the default: it overrides');
        final reverted = variant.withoutEffectOverride('glow');
        expect(reverted.effects, isEmpty);
        expect(reverted.values, isEmpty);
        expect(reverted.resolve(parent).isOn('glow'), isFalse);
        final off = variant.withEffect('outline', false);
        expect(off.resolve(parent).isOn('outline'), isFalse);
      },
    );

    test('checks its parent', () {
      expect(const Material2DFile(parent: 'hero.material.json').validate(), [
        contains('not a .material2d.json'),
      ]);
    });
  });

  test('a format 1 file said colour: it reads as color, and writes 2', () {
    final file = Material2DFile.parse(
      '{"formatVersion": 1, "tint": {"colour": 4286611584}, '
      '"dissolve": {"edgeColour": 4294901760}}',
    );
    expect(file.color('tint.color'), 4286611584);
    expect(file.color('dissolve.edgeColor'), 4294901760);
    final json = file.toJson();
    expect(json['formatVersion'], 2);
    expect(json['tint'], {'color': 4286611584});
    expect(json['dissolve'], {'edgeColor': 4294901760});
    expect(
      () => Material2DFile.parse('{"formatVersion": 2, "tint": {"colour": 1}}'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Tint has no "colour"'),
        ),
      ),
      reason: 'format 2 knows only color',
    );
  });

  test('effects and their values are found by key', () {
    final (effect, param) = Material2DEffects.param('flash.amount')!;
    expect(effect.label, 'Flash');
    expect(param.animatable, isTrue);
    expect(Material2DEffects.param('normalMap.map')!.$2.animatable, isFalse);
    expect(Material2DEffects.param('flash'), isNull);
    expect(Material2DEffects.param('sparkle.amount'), isNull);
    expect(Material2DEffects.forKind(Material2DKind.screen).map((e) => e.id), [
      'pixelate',
      'crt',
      'aberration',
      'bloom',
      'grade',
      'gradientMap',
      'greyscale',
      'scanlines',
      'vignette',
      'grain',
    ]);
    expect(Material2DEffects.param('bloom.threshold')!.$2.animatable, isTrue);
    expect(
      () => const Material2DFile().valueOf('sparkle.amount'),
      throwsArgumentError,
    );
    expect(
      Material2DFile.isMaterial2DPath('assets/fx/Hero.MATERIAL2D.json'),
      isTrue,
    );
    expect(
      Material2DFile.isMaterial2DPath('assets/fx/hero.material.json'),
      isFalse,
    );
    expect(
      Material3DFile.isMaterial3DPath('assets/fx/hero.material2d.json'),
      isFalse,
    );
  });
}
