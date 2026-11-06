/// The scene format's step from v4 to v5.
library;

import 'package:meta/meta.dart';

import '../../migration/migration_run.dart';
import 'scene_migration.dart';

/// v4 → v5: UI that keeps its look.
///
/// The old `TextComponent` saved its words and its box and nothing else —
/// colour, size and alignment lived in a Flutter `TextStyle` that was never
/// written to the file, so every save quietly reset them. The new one holds
/// a `UiTextStyle` instead, and old scenes come across with the text they
/// had, at the size the old default drew it.
@internal
class V4ToV5 extends SceneMigration {
  /// The v4 → v5 step: a `TextComponent` gets a white 16pt `style`, the
  /// `body` role and centred, unwrapped text; a `ButtonComponent` gets a
  /// white, bold 13pt `labelStyle`.
  const V4ToV5();

  @override
  int get from => 4;

  @override
  Map<String, dynamic> apply(Map<String, dynamic> json, MigrationRun run) {
    final list = json['entities'];
    if (list is! List) return json;
    for (final entity in list.whereType<Map<String, dynamic>>()) {
      final components = entity['components'];
      if (components is List) {
        for (var i = 0; i < components.length; i++) {
          final c = components[i];
          if (c is! Map) continue;
          final fields = c['fields'];
          if (fields is! Map) continue;
          switch (c['type']) {
            case 'TextComponent':
              _text(fields);
            case 'ButtonComponent':
              _button(fields);
          }
        }
      }
      for (final migrate in run.hooks.perEntity(from)) {
        migrate(entity, json);
      }
    }
    return json;
  }

  /// The old component's look, as the old painter drew it: white, 16pt,
  /// centred. That is what these scenes have been showing, so that is what
  /// they keep.
  static void _text(Map fields) {
    fields['textValue'] = fields.remove('textValue') ?? 'Text';
    fields['style'] = <String, dynamic>{'size': 16.0, 'color': 0xFFFFFFFF};
    fields['styleRole'] = 'body';
    fields['align'] = 'center';
    fields['overflow'] = 'visible';
    fields['wrap'] = false;
    fields['revealSpeed'] = 0.0;
  }

  /// A button's label carried its own style in the same way.
  static void _button(Map fields) {
    fields['label'] = fields.remove('label') ?? 'Button';
    fields['labelStyle'] = <String, dynamic>{
      'size': 13.0,
      'weight': 700,
      'color': 0xFFFFFFFF,
    };
  }
}
