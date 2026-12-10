/// What a 2-D material can do: its effects, each a switch with values, in
/// the order they are applied.
library;

/// What a 2-D material is put on.
enum Material2DKind {
  /// A sprite, a shape or a tile layer: drawn through the material.
  sprite,

  /// The whole frame, from a camera: drawn after everything else.
  screen,
}

/// What kind of value a [Material2DParam] holds, and how a file saves it.
enum Material2DValue {
  /// A number (`double`), between [Material2DParam.min] and `max`.
  number,

  /// A colour: 32-bit ARGB in sRGB (`int`).
  color,

  /// On or off (`bool`).
  toggle,

  /// A project path to an image (`String`); empty for none.
  path,

  /// Two numbers, x then y (`[x, y]`).
  pair,

  /// One of [Material2DParam.choices] (`String`).
  choice,

  /// Gradient stops: `[[at, colour], ...]`, `at` rising from 0 to 1.
  stops,

  /// Colour swaps: `[[from, to], ...]`.
  swaps,
}

/// One value of a [Material2DEffect].
final class Material2DParam {
  /// A value saved as [name], shown as [label], of [type], at [fallback]
  /// when a file does not say; [min], [max], [unit], [choices] and
  /// [maxItems] as its type needs them.
  const Material2DParam(
    this.name,
    this.label,
    this.type,
    this.fallback, {
    this.min,
    this.max,
    this.unit = '',
    this.choices = const [],
    this.maxItems = 0,
  });

  /// Its name inside the effect, as saved.
  final String name;

  /// What a person calls it.
  final String label;

  /// What kind of value it holds, and how a file saves it.
  final Material2DValue type;

  /// Its value when a file does not say, in the shape a file saves it.
  final Object fallback;

  /// [Material2DValue.number] and [Material2DValue.pair]: the range.
  final double? min, max;

  /// What it is measured in, for a person: `px`, `s`, `°`.
  final String unit;

  /// [Material2DValue.choice]: the names it may be.
  final List<String> choices;

  /// [Material2DValue.stops] and [Material2DValue.swaps]: the most entries.
  final int maxItems;

  /// Whether the game can change it while it runs, per entity: from code;
  /// a number or a pair also from the Timeline (a colour is changed from
  /// code only).
  bool get animatable =>
      type == Material2DValue.number ||
      type == Material2DValue.color ||
      type == Material2DValue.pair;
}

/// A switch in a 2-D material: off unless the file turns it on.
final class Material2DEffect {
  /// The effect saved as [id], shown as [label] in [group], with [params];
  /// for the [kinds] of material it works on, doing what [description]
  /// says.
  const Material2DEffect(
    this.id,
    this.label,
    this.group,
    this.params, {
    this.kinds = const {Material2DKind.sprite},
    this.description = '',
  });

  /// Its name, as saved.
  final String id;

  /// What a person calls it.
  final String label;

  /// Where an editor shows it: `color`, `edges`, `motion`, `light` or
  /// `screen`.
  final String group;

  /// Its values, in the order an editor shows them.
  final List<Material2DParam> params;

  /// The kinds of material it works on.
  final Set<Material2DKind> kinds;

  /// What it does, in a sentence.
  final String description;

  /// Its param called [name], or null.
  Material2DParam? param(String name) {
    for (final p in params) {
      if (p.name == name) return p;
    }
    return null;
  }
}

const _both = {Material2DKind.sprite, Material2DKind.screen};
const _screen = {Material2DKind.screen};

/// Every effect a 2-D material can switch on, in the order a material
/// applies them (and a file saves them).
abstract final class Material2DEffects {
  /// Every effect, in the order they are applied.
  static const List<Material2DEffect> all = [
    // ── Moving the picture ──────────────────────────────────────────────
    Material2DEffect('wave', 'Wave', 'motion', [
      Material2DParam(
        'amplitude',
        'Amplitude',
        Material2DValue.number,
        2.0,
        min: 0,
        max: 64,
        unit: 'px',
      ),
      Material2DParam(
        'wavelength',
        'Wavelength',
        Material2DValue.number,
        32.0,
        min: 1,
        max: 512,
        unit: 'px',
      ),
      Material2DParam(
        'speed',
        'Speed',
        Material2DValue.number,
        1.0,
        min: -20,
        max: 20,
        unit: '/s',
      ),
      Material2DParam(
        'direction',
        'Direction',
        Material2DValue.choice,
        'horizontal',
        choices: ['horizontal', 'vertical'],
      ),
    ], description: 'Rows (or columns) sway from side to side.'),
    Material2DEffect(
      'scroll',
      'Scroll',
      'motion',
      [
        Material2DParam(
          'speed',
          'Speed',
          Material2DValue.pair,
          [16.0, 0.0],
          min: -1024,
          max: 1024,
          unit: 'px/s',
        ),
      ],
      description:
          'The picture slides inside its frame and wraps: water, lava, belts.',
    ),
    Material2DEffect(
      'pixelate',
      'Pixelate',
      'screen',
      [
        Material2DParam(
          'size',
          'Pixel size',
          Material2DValue.number,
          4.0,
          min: 1,
          max: 64,
          unit: 'px',
        ),
      ],
      kinds: _screen,
      description: 'The frame drawn in big square pixels.',
    ),
    Material2DEffect(
      'crt',
      'CRT',
      'screen',
      [
        Material2DParam(
          'curvature',
          'Curvature',
          Material2DValue.number,
          0.15,
          min: 0,
          max: 1,
        ),
        Material2DParam(
          'aberration',
          'Colour fringe',
          Material2DValue.number,
          1.0,
          min: 0,
          max: 16,
          unit: 'px',
        ),
      ],
      kinds: _screen,
      description: 'A bulging old screen with colour fringes at the edges.',
    ),
    Material2DEffect(
      'aberration',
      'Chromatic aberration',
      'screen',
      [
        Material2DParam(
          'amount',
          'Spread',
          Material2DValue.number,
          2.0,
          min: 0,
          max: 32,
          unit: 'px',
        ),
      ],
      kinds: _screen,
      description:
          'Red and blue drift apart towards the edges, as through a cheap lens.',
    ),
    Material2DEffect(
      'bloom',
      'Bloom',
      'screen',
      [
        Material2DParam(
          'amount',
          'Strength',
          Material2DValue.number,
          0.8,
          min: 0,
          max: 4,
        ),
        Material2DParam(
          'threshold',
          'Threshold',
          Material2DValue.number,
          0.6,
          min: 0,
          max: 1,
        ),
        Material2DParam(
          'radius',
          'Spread',
          Material2DValue.number,
          12.0,
          min: 1,
          max: 64,
          unit: 'px',
        ),
      ],
      kinds: _screen,
      description:
          'Bright things glow: their light spills over what is around them.',
    ),

    // ── Colour ──────────────────────────────────────────────────────────
    Material2DEffect(
      'paletteSwap',
      'Palette swap',
      'color',
      [
        Material2DParam(
          'swaps',
          'Swaps',
          Material2DValue.swaps,
          <Object>[],
          maxItems: 8,
        ),
        Material2DParam(
          'tolerance',
          'Tolerance',
          Material2DValue.number,
          0.02,
          min: 0,
          max: 1,
        ),
      ],
      description:
          'Each listed colour becomes another: team colours, a second player.',
    ),
    Material2DEffect(
      'grade',
      'Colour grade',
      'screen',
      [
        Material2DParam(
          'brightness',
          'Brightness',
          Material2DValue.number,
          0.0,
          min: -1,
          max: 1,
        ),
        Material2DParam(
          'contrast',
          'Contrast',
          Material2DValue.number,
          1.0,
          min: 0,
          max: 2,
        ),
        Material2DParam(
          'saturation',
          'Saturation',
          Material2DValue.number,
          1.0,
          min: 0,
          max: 2,
        ),
        Material2DParam(
          'hue',
          'Hue shift',
          Material2DValue.number,
          0.0,
          min: -180,
          max: 180,
          unit: '°',
        ),
        Material2DParam('tint', 'Tint', Material2DValue.color, 0xFFFFFFFF),
      ],
      kinds: _screen,
      description:
          'Brightness, contrast, saturation, hue and a tint for the whole frame.',
    ),
    Material2DEffect(
      'gradientMap',
      'Gradient map',
      'color',
      [
        Material2DParam('stops', 'Gradient', Material2DValue.stops, <Object>[
          <Object>[0.0, 0xFF000000],
          <Object>[1.0, 0xFFFFFFFF],
        ], maxItems: 8),
        Material2DParam(
          'amount',
          'Amount',
          Material2DValue.number,
          1.0,
          min: 0,
          max: 1,
        ),
      ],
      kinds: _both,
      description:
          'Brightness picks a colour from a gradient: night, heat, sepia.',
    ),
    Material2DEffect(
      'greyscale',
      'Greyscale',
      'color',
      [
        Material2DParam(
          'amount',
          'Amount',
          Material2DValue.number,
          1.0,
          min: 0,
          max: 1,
        ),
      ],
      kinds: _both,
      description: 'Colour drained away.',
    ),
    Material2DEffect('tint', 'Tint', 'color', [
      Material2DParam('color', 'Colour', Material2DValue.color, 0xFFFFFFFF),
    ], description: 'Multiplied by a colour; its alpha fades the whole thing.'),
    Material2DEffect(
      'flash',
      'Flash',
      'color',
      [
        Material2DParam('color', 'Colour', Material2DValue.color, 0xFFFFFFFF),
        Material2DParam(
          'amount',
          'Amount',
          Material2DValue.number,
          0.0,
          min: 0,
          max: 1,
        ),
      ],
      description:
          'Filled with a colour by an amount the game sets: hit flashes, pick-ups.',
    ),

    // ── Light ───────────────────────────────────────────────────────────
    Material2DEffect(
      'normalMap',
      'Normal map',
      'light',
      [
        Material2DParam('map', 'Map', Material2DValue.path, ''),
        Material2DParam(
          'strength',
          'Strength',
          Material2DValue.number,
          1.0,
          min: 0,
          max: 4,
        ),
        // OpenGL-style maps have green up; DirectX-style (some tools'),
        // green down.
        Material2DParam(
          'directX',
          'Green down (DirectX)',
          Material2DValue.toggle,
          false,
        ),
      ],
      description:
          'Shading from 2-D lights follows the bumps a normal map draws.',
    ),
    Material2DEffect(
      'emissive',
      'Emissive',
      'light',
      [
        Material2DParam(
          'amount',
          'Amount',
          Material2DValue.number,
          1.0,
          min: 0,
          max: 1,
        ),
        Material2DParam('map', 'Mask', Material2DValue.path, ''),
      ],
      description:
          'Glows in the dark: drawn at full brightness whatever the lights (where the mask is white).',
    ),

    // ── Coming and going ────────────────────────────────────────────────
    Material2DEffect(
      'dissolve',
      'Dissolve',
      'motion',
      [
        Material2DParam(
          'amount',
          'Amount',
          Material2DValue.number,
          0.0,
          min: 0,
          max: 1,
        ),
        Material2DParam(
          'edgeColor',
          'Edge colour',
          Material2DValue.color,
          0xFFFF8800,
        ),
        Material2DParam(
          'edgeWidth',
          'Edge width',
          Material2DValue.number,
          0.1,
          min: 0,
          max: 1,
        ),
        Material2DParam(
          'scale',
          'Grain',
          Material2DValue.number,
          6.0,
          min: 1,
          max: 64,
          unit: 'px',
        ),
      ],
      description:
          'Eaten away in a noisy pattern as the amount rises, with a burning edge.',
    ),
    Material2DEffect(
      'shine',
      'Shine',
      'motion',
      [
        Material2DParam('color', 'Colour', Material2DValue.color, 0xC0FFFFFF),
        Material2DParam(
          'width',
          'Width',
          Material2DValue.number,
          0.2,
          min: 0,
          max: 1,
        ),
        Material2DParam(
          'angle',
          'Angle',
          Material2DValue.number,
          30.0,
          min: -90,
          max: 90,
          unit: '°',
        ),
        Material2DParam(
          'duration',
          'Sweep time',
          Material2DValue.number,
          0.6,
          min: 0.05,
          max: 10,
          unit: 's',
        ),
        Material2DParam(
          'interval',
          'Pause',
          Material2DValue.number,
          2.0,
          min: 0,
          max: 60,
          unit: 's',
        ),
      ],
      description:
          'A bright band sweeps across now and then: coins, gems, buttons.',
    ),

    // ── Around the edges ────────────────────────────────────────────────
    Material2DEffect('outline', 'Outline', 'edges', [
      Material2DParam('color', 'Colour', Material2DValue.color, 0xFF000000),
      Material2DParam(
        'width',
        'Width',
        Material2DValue.number,
        1.0,
        min: 0,
        max: 16,
        unit: 'px',
      ),
    ], description: 'A line of a colour all round the outside.'),
    Material2DEffect('glow', 'Glow', 'edges', [
      Material2DParam('color', 'Colour', Material2DValue.color, 0xFFFFFFFF),
      Material2DParam(
        'radius',
        'Radius',
        Material2DValue.number,
        6.0,
        min: 0,
        max: 32,
        unit: 'px',
      ),
      Material2DParam(
        'strength',
        'Strength',
        Material2DValue.number,
        1.0,
        min: 0,
        max: 4,
      ),
    ], description: 'A soft halo of a colour around the outside.'),
    Material2DEffect('dropShadow', 'Drop shadow', 'edges', [
      Material2DParam('color', 'Colour', Material2DValue.color, 0x80000000),
      Material2DParam(
        'offset',
        'Offset',
        Material2DValue.pair,
        [3.0, 3.0],
        min: -64,
        max: 64,
        unit: 'px',
      ),
      Material2DParam(
        'softness',
        'Softness',
        Material2DValue.number,
        0.0,
        min: 0,
        max: 16,
        unit: 'px',
      ),
    ], description: 'A shadow of its shape, moved aside.'),

    // ── The frame's edges ───────────────────────────────────────────────
    Material2DEffect(
      'scanlines',
      'Scanlines',
      'screen',
      [
        Material2DParam(
          'amount',
          'Amount',
          Material2DValue.number,
          0.25,
          min: 0,
          max: 1,
        ),
        Material2DParam(
          'size',
          'Spacing',
          Material2DValue.number,
          3.0,
          min: 1,
          max: 16,
          unit: 'px',
        ),
      ],
      kinds: _screen,
      description: 'Dark lines across the frame, like an old screen.',
    ),
    Material2DEffect(
      'vignette',
      'Vignette',
      'screen',
      [
        Material2DParam(
          'amount',
          'Amount',
          Material2DValue.number,
          0.5,
          min: 0,
          max: 1,
        ),
        Material2DParam(
          'softness',
          'Softness',
          Material2DValue.number,
          0.5,
          min: 0,
          max: 1,
        ),
        Material2DParam('color', 'Colour', Material2DValue.color, 0xFF000000),
      ],
      kinds: _screen,
      description: 'The corners of the frame darkened.',
    ),
    Material2DEffect(
      'grain',
      'Film grain',
      'screen',
      [
        Material2DParam(
          'amount',
          'Amount',
          Material2DValue.number,
          0.06,
          min: 0,
          max: 1,
        ),
        Material2DParam(
          'size',
          'Size',
          Material2DValue.number,
          1.0,
          min: 1,
          max: 8,
          unit: 'px',
        ),
      ],
      kinds: _screen,
      description: 'Fine moving noise over the frame, like film.',
    ),
  ];

  /// The effect called [id], or null.
  static Material2DEffect? byId(String id) {
    for (final e in all) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// The effects that work on [kind], in order.
  static List<Material2DEffect> forKind(Material2DKind kind) => [
    for (final e in all)
      if (e.kinds.contains(kind)) e,
  ];

  /// The param a key (`effect.name`, as `flash.amount`) names, with its
  /// effect; null when there is none.
  static (Material2DEffect, Material2DParam)? param(String key) {
    final dot = key.indexOf('.');
    if (dot < 0) return null;
    final effect = byId(key.substring(0, dot));
    final param = effect?.param(key.substring(dot + 1));
    return param == null ? null : (effect!, param);
  }
}
