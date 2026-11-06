import 'dart:convert';

import '../foundation/json_reading.dart';
import '../foundation/unsupported_format_version.dart';
import 'material_2d_effects.dart';

/// A 2-D material saved in its own file (`*.material2d.json`): effects for
/// sprites, shapes and tile layers ([Material2DKind.sprite]), or for the
/// whole frame from a camera ([Material2DKind.screen]).
///
/// Each effect in [Material2DEffects] is a switch: off unless the file
/// turns it on, with values that fall back to the effect's own. Values are
/// kept by key — `effect.name`, as `flash.amount` — which is also how an
/// entity overrides one and how the Timeline animates one.
///
/// ```json
/// {
///   "formatVersion": 2,
///   "outline": {"color": 4278190080, "width": 2},
///   "flash": {}
/// }
/// ```
///
/// A **variant** names a [parent]: an effect it does not mention is the
/// parent's, `"flash": false` turns one off, and an effect's values are the
/// parent's except those it gives. Read one through [MaterialChain] (or
/// [resolve]) before drawing with it.
final class Material2DFile {
  /// A [kind] material switching [effects] on (or, in a variant of
  /// [parent], off) with the [values] it gives; a sprite material with
  /// nothing on by default.
  const Material2DFile({
    this.kind = Material2DKind.sprite,
    this.parent = '',
    this.effects = const {},
    this.values = const {},
  });

  /// The version this writes, and the newest it reads. Format 2 keys a
  /// colour value `color` (`edgeColor`), as a 3-D material does; format 1
  /// said `colour` (`edgeColour`), and still reads.
  static const int formatVersion = 2;

  /// The values format 1 named otherwise: its name → format 2's. A scene
  /// saved before format 11 keys an entity's own values (its overrides) the
  /// same way, and they are renamed as it migrates (`SceneFormat.migrate`).
  static const Map<String, String> format1Names = {
    'colour': 'color',
    'edgeColour': 'edgeColor',
  };

  /// How files of this format end.
  static const String ending = '.material2d.json';

  /// The endings an image path may have.
  static const List<String> imageEndings = [
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.bmp',
    '.gif',
  ];

  /// What it is put on: a sprite, shape or tile layer, or the whole frame.
  final Material2DKind kind;

  /// The material this one is a variant of, by path; empty for none.
  final String parent;

  /// The effects this file switches, by id: on, or — in a variant — off.
  final Map<String, bool> effects;

  /// The values this file gives, by key (`effect.name`), as saved.
  final Map<String, Object> values;

  /// Whether it is a variant of another material.
  bool get isVariant => parent.isNotEmpty;

  /// Whether [path] names a 2-D material file.
  static bool isMaterial2DPath(String path) =>
      path.toLowerCase().endsWith(ending);

  /// Whether the effect [id] is on.
  bool isOn(String id) => effects[id] ?? false;

  /// The effects that are on, in the order they are applied.
  List<Material2DEffect> get onEffects => [
    for (final e in Material2DEffects.all)
      if (isOn(e.id)) e,
  ];

  /// The value of [key] (`effect.name`): this file's, or the effect's own.
  /// Throws an [ArgumentError] for a key no effect has.
  Object valueOf(String key) {
    final own = values[key];
    if (own != null) return own;
    final found = Material2DEffects.param(key);
    if (found == null) {
      throw ArgumentError.value(key, 'key', 'No 2-D material effect has it');
    }
    return found.$2.fallback;
  }

  /// [valueOf] a [Material2DValue.number].
  double number(String key) => (valueOf(key) as num).toDouble();

  /// [valueOf] a [Material2DValue.color].
  int color(String key) => (valueOf(key) as num).toInt();

  /// [valueOf] a [Material2DValue.toggle].
  bool toggle(String key) => valueOf(key) as bool;

  /// [valueOf] a [Material2DValue.path] or [Material2DValue.choice].
  String text(String key) => valueOf(key) as String;

  /// [valueOf] a [Material2DValue.pair].
  (double, double) pair(String key) {
    final v = valueOf(key) as List;
    return ((v[0] as num).toDouble(), (v[1] as num).toDouble());
  }

  /// [valueOf] a [Material2DValue.stops]: where each colour sits (0-1).
  List<(double, int)> stops(String key) => [
    for (final s in valueOf(key) as List)
      ((((s as List)[0]) as num).toDouble(), (s[1] as num).toInt()),
  ];

  /// [valueOf] a [Material2DValue.swaps]: each colour and what it becomes.
  List<(int, int)> swaps(String key) => [
    for (final s in valueOf(key) as List)
      ((((s as List)[0]) as num).toInt(), (s[1] as num).toInt()),
  ];

  /// What is wrong with it, for a person; empty when nothing is. Never
  /// throws.
  List<String> validate() {
    final problems = <String>[];
    if (isVariant && !isMaterial2DPath(parent)) {
      problems.add('Its parent "$parent" is not a $ending file.');
    }
    for (final id in effects.keys) {
      final effect = Material2DEffects.byId(id);
      if (effect == null) {
        problems.add('It switches "$id", which is no 2-D material effect.');
      } else if (effects[id]! && !effect.kinds.contains(kind)) {
        problems.add(
          '${effect.label} works on ${effect.kinds.map((k) => k.name).join(' and ')} materials, not ${kind.name} ones.',
        );
      }
    }
    for (final MapEntry(:key, :value) in values.entries) {
      final found = Material2DEffects.param(key);
      if (found == null) {
        problems.add('It sets "$key", which no 2-D material effect has.');
        continue;
      }
      final (effect, param) = found;
      final where = '${effect.label} ${param.label.toLowerCase()}';
      try {
        _check(param, value, where, problems);
      } on TypeError {
        problems.add('$where has the wrong kind of value ($value).');
      }
    }
    return problems;
  }

  static void _check(
    Material2DParam param,
    Object value,
    String where,
    List<String> problems,
  ) {
    switch (param.type) {
      case Material2DValue.number:
        final v = (value as num).toDouble();
        if (!v.isFinite ||
            (param.min != null && v < param.min!) ||
            (param.max != null && v > param.max!)) {
          problems.add(
            '$where is ${_shown(v)}; it goes from ${_shown(param.min)} to ${_shown(param.max)}.',
          );
        }
      case Material2DValue.pair:
        for (final n in value as List) {
          final v = (n as num).toDouble();
          if (!v.isFinite ||
              (param.min != null && v < param.min!) ||
              (param.max != null && v > param.max!)) {
            problems.add(
              '$where has ${_shown(v)}; each goes from ${_shown(param.min)} to ${_shown(param.max)}.',
            );
          }
        }
      case Material2DValue.path:
        final p = value as String;
        if (p.isNotEmpty && !imageEndings.any(p.toLowerCase().endsWith)) {
          problems.add('$where "$p" is not an image.');
        }
      case Material2DValue.stops:
        final list = value as List;
        if (list.length < 2) problems.add('$where needs at least two colours.');
        if (list.length > param.maxItems) {
          problems.add(
            '$where has ${list.length} colours; at most ${param.maxItems} are used.',
          );
        }
        var last = -1.0;
        for (final s in list) {
          final at = ((s as List)[0] as num).toDouble();
          if (at < 0 || at > 1) {
            problems.add(
              '$where has a colour at ${_shown(at)}; they sit from 0 to 1.',
            );
          }
          if (at < last) problems.add('$where\'s colours are out of order.');
          last = at;
        }
      case Material2DValue.swaps:
        final list = value as List;
        if (list.length > param.maxItems) {
          problems.add(
            '$where has ${list.length} swaps; at most ${param.maxItems} are used.',
          );
        }
      case Material2DValue.color:
      case Material2DValue.toggle:
      case Material2DValue.choice:
        break;
    }
  }

  /// [v] as a person reads it, the same on every platform: `2`, not `2.0`.
  static String _shown(double? v) => v == null
      ? 'any'
      : (v.isFinite && v == v.roundToDouble() ? '${v.toInt()}' : '$v');

  /// The format version [json] declares (1 when it declares none).
  static int versionOf(Map json) => readFormatVersion(
    json,
    'formatVersion',
    kind: '2-D material',
    missing: 1,
  );

  /// Reads a saved 2-D material. Throws an [UnsupportedFormatVersionException]
  /// for one newer than this reads, a [FormatException] for one that is
  /// broken — an effect or value it does not know, a value of the wrong type.
  factory Material2DFile.fromJson(Map json) {
    final version = versionOf(json);
    if (version > formatVersion) {
      throw UnsupportedFormatVersionException(
        '2-D material',
        version,
        formatVersion,
      );
    }
    return readingJson('2-D material', () => _fromJson(json, version));
  }

  /// Reads [source], a 2-D material file's text.
  factory Material2DFile.parse(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('This 2-D material is not JSON: ${e.message}');
    }
    if (json is! Map) {
      throw const FormatException('A 2-D material file holds a JSON object.');
    }
    return Material2DFile.fromJson(json);
  }

  static Material2DFile _fromJson(Map json, int version) {
    final kindName = json['kind'] as String? ?? Material2DKind.sprite.name;
    final kind = Material2DKind.values
        .where((k) => k.name == kindName)
        .firstOrNull;
    if (kind == null) {
      throw FormatException(
        '"kind" is "$kindName", which is none of ${Material2DKind.values.map((k) => k.name).join(', ')}.',
      );
    }
    final parent = json['parent'] as String? ?? '';
    final effects = <String, bool>{};
    final values = <String, Object>{};
    for (final MapEntry(:key, :value) in json.entries) {
      if (key == 'formatVersion' || key == 'kind' || key == 'parent') continue;
      final effect = Material2DEffects.byId('$key');
      if (effect == null) {
        throw FormatException('"$key" is no 2-D material effect.');
      }
      if (value == false) {
        // Off: only a variant has a parent's effect to turn off.
        if (parent.isNotEmpty) effects[effect.id] = false;
        continue;
      }
      if (value is! Map) {
        throw FormatException(
          '"$key" holds its values ({...}) or false, not $value.',
        );
      }
      effects[effect.id] = true;
      for (final MapEntry(key: saved, value: v) in value.entries) {
        final name = version < 2
            ? format1Names['$saved'] ?? '$saved'
            : '$saved';
        final param = effect.param(name);
        if (param == null) {
          throw FormatException('${effect.label} has no "$name".');
        }
        values['${effect.id}.$name'] = _read(param, v, '${effect.id}.$name');
      }
    }
    return Material2DFile(
      kind: kind,
      parent: parent,
      effects: effects,
      values: values,
    );
  }

  /// [v] as [param] keeps it, or a [FormatException] naming [key].
  static Object _read(Material2DParam param, Object? v, String key) {
    Never wrong(String wanted) =>
        throw FormatException('"$key" is $v; it should be $wanted.');
    double number(Object? n) => n is num ? n.toDouble() : wrong('a number');
    int color(Object? n) =>
        n is num && n == n.roundToDouble() && n >= 0 && n <= 0xFFFFFFFF
        ? n.toInt()
        : wrong('a colour (an ARGB number)');
    List<Object> rows(List<Object Function(Object?)> cells) {
      if (v is! List) wrong('a list');
      return [
        for (final row in v)
          if (row is List && row.length == cells.length)
            <Object>[for (var i = 0; i < cells.length; i++) cells[i](row[i])]
          else
            wrong('a list of rows of ${cells.length}'),
      ];
    }

    switch (param.type) {
      case Material2DValue.number:
        return number(v);
      case Material2DValue.color:
        return color(v);
      case Material2DValue.toggle:
        return v is bool ? v : wrong('true or false');
      case Material2DValue.path:
        return v is String ? v : wrong('a path');
      case Material2DValue.pair:
        if (v is! List || v.length != 2) wrong('two numbers, [x, y]');
        return <double>[number(v[0]), number(v[1])];
      case Material2DValue.choice:
        return v is String && param.choices.contains(v)
            ? v
            : wrong('one of ${param.choices.join(', ')}');
      case Material2DValue.stops:
        return rows([number, color]);
      case Material2DValue.swaps:
        return rows([color, color]);
    }
  }

  /// As saved: the version and kind, then each effect it switches with the
  /// values it gives — for a plain file only those that differ from the
  /// effect's own; for a variant, every one, since each overrides its
  /// parent.
  Map<String, dynamic> toJson() => {
    'formatVersion': formatVersion,
    if (kind != Material2DKind.sprite) 'kind': kind.name,
    if (isVariant) 'parent': parent,
    for (final effect in Material2DEffects.all)
      if (effects[effect.id] == true)
        effect.id: {
          for (final p in effect.params)
            if (values['${effect.id}.${p.name}'] case final v?)
              if (isVariant || jsonEncode(v) != jsonEncode(p.fallback))
                p.name: v,
        }
      else if (effects[effect.id] == false && isVariant)
        effect.id: false,
  };

  /// The file's text: indented JSON with a newline at the end.
  String encode() =>
      '${const JsonEncoder.withIndent('  ').convert(toJson())}\n';

  /// Every file it uses: the images its effects that are on name, and its
  /// parent.
  List<String> get paths => [
    for (final effect in onEffects)
      for (final p in effect.params)
        if (p.type == Material2DValue.path)
          if (values['${effect.id}.${p.name}'] case final String path
              when path.isNotEmpty)
            path,
    if (isVariant) parent,
  ];

  /// This variant laid over [base], its parent already resolved: the
  /// parent's effects and values with this file's on top. Not a variant any
  /// more.
  Material2DFile resolve(Material2DFile base) {
    if (!isVariant) return this;
    final on = <String, bool>{
      for (final e in base.effects.entries)
        if (e.value) e.key: true,
    };
    for (final e in effects.entries) {
      if (e.value) {
        on[e.key] = true;
      } else {
        on.remove(e.key);
      }
    }
    return Material2DFile(
      kind: base.kind,
      effects: on,
      values: {...base.values, ...values},
    );
  }

  /// With the effect [id] switched [on] (in a variant, `false` turns the
  /// parent's off).
  Material2DFile withEffect(String id, bool on) {
    final next = {...effects};
    if (on || isVariant) {
      next[id] = on;
    } else {
      next.remove(id);
    }
    return _with(effects: next);
  }

  /// With [key] (`effect.name`) set to [value]; a variant's effect it
  /// belongs to counts as switched on by it.
  Material2DFile withValue(String key, Object value) {
    final found = Material2DEffects.param(key);
    if (found == null) {
      throw ArgumentError.value(key, 'key', 'No 2-D material effect has it');
    }
    return _with(
      effects: isVariant ? {...effects, found.$1.id: true} : effects,
      values: {...values, key: value},
    );
  }

  /// Without its own [key]: the parent's (or the effect's) value shows.
  Material2DFile withoutValue(String key) =>
      _with(values: {...values}..remove(key));

  /// A variant without anything of its own for effect [id]: the parent's
  /// switch and values show again.
  Material2DFile withoutEffectOverride(String id) => _with(
    effects: {...effects}..remove(id),
    values: {
      for (final e in values.entries)
        if (!e.key.startsWith('$id.')) e.key: e.value,
    },
  );

  /// A copy with its [kind] or [parent] replaced; effects and values kept.
  Material2DFile copyWith({Material2DKind? kind, String? parent}) =>
      _with(kind: kind, parent: parent);

  Material2DFile _with({
    Material2DKind? kind,
    String? parent,
    Map<String, bool>? effects,
    Map<String, Object>? values,
  }) => Material2DFile(
    kind: kind ?? this.kind,
    parent: parent ?? this.parent,
    effects: effects ?? this.effects,
    values: values ?? this.values,
  );

  @override
  bool operator ==(Object other) =>
      other is Material2DFile &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}
