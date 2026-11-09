# Just Game Engine Formats

The saved file formats of the [Just Game Engine](https://engine.justunknown.com/), in pure Dart: no Flutter, no `dart:ui`, no `dart:io`.

The engine, the editor and the `just` command-line tool all use this package, so a scene migrated by `just upgrade` is byte for byte the scene the engine would have migrated on load.

| Format | What | Current |
|---|---|---|
| `SceneFormat` | `*.scene.json`, with the packages' own rules as `MigrationHooks` | 11 |
| `TimelineFormat` | `*.timeline.json`, and the timelines a scene keeps inline | 3 |
| `AnimatorGraph` | `*.animator.json`: layers, machines, states, transitions, blend trees, events and drivers | 3 |
| `AnimatorOverrideSet` | `*.animoverride.json`: a graph's logic with other clips | 1 |
| `PrefabFile` | `*.prefab.json`, with `PrefabInstance`, `PrefabExpander`, `PrefabCollapse` and `PrefabApply` | 1 |
| `Material3DFile` | `*.material.json` | 1 |
| `Material2DFile` | `*.material2d.json`, with `Material2DEffects` | 2 |
| `TagsFile`, `PhysicsLayersFile` | `assets/project/tags.json`, `assets/project/physics.json` | 1 |
| `EditorHeartbeat` | `.dart_tool/just_core_cli/editor.lock`, which the editor writes while it has the project open and `just` reads before it writes scenes | none |

```dart
import 'dart:convert';
import 'package:just_game_engine_formats/just_game_engine_formats.dart';

void main() {
  const text = '{"name": "level_01", "entities": []}';
  final scene = jsonDecode(text) as Map<String, dynamic>;
  final result = SceneFormat.migrateWithReport(scene);
  print('v${result.fromVersion} -> v${SceneFormat.current}');
  for (final note in result.notes) {
    print(note);
  }
}
```

A file newer than this package reads throws `UnsupportedFormatVersionException`. A broken one throws a plain `FormatException`: a version that is not a whole number, or a value of the wrong type. Both are `FormatException`s, so one `on FormatException` catches either.

## Renaming a saved component

A scene saves each component by its type name, and a kit saves its own components the same way. To rename one, a kit adds the old name to its engine's migration hooks when it is installed (`context.migrations` in `just_game_engine`):

```dart
void addRenames(MigrationHooks migrations) {
  migrations.renamedTypes['CollectibleComponent'] = 'Pickup2DComponent';
  // A renamed field, filed by the component's name now.
  migrations.renamedFields['Pickup2DComponent'] = {'value': 'points'};
}
```

Every load applies these, **whatever version a file is in** — a scene already at the current format too:

- `SceneFormat.migrate` renames each component of a scene, what its prefab instances name (the components and fields they change, the components they add and take off), and what the timelines it keeps inline key;
- `PrefabFile.migrated` does the same for a prefab file's entities;
- `TimelineFormat.migrate` renames the component and field each track of a timeline keys.

A file saved with the old name loads with the new one, and is saved with it the next time. `SceneMigrationResult.migrated` says when anything changed; when nothing did, the scene you passed in comes back as it was.

- **Keep the old entries when renaming again.** Renames chain: with `A → B`, and later `B → C`, a file that saved either `A` or `B` loads as `C`. Names that loop (`A → B`, `B → A`) are a `StateError` as soon as a file is migrated.
- **Never give an old name to another component.** Every file naming it would be renamed.
- **A kit's rules for one format step see the names of that step.** `perType(n)` and `perEntity(n)` rules run on files older than step `n` with the names those files had then; the step from v10 to v11 renames before its own `perEntity(10)` rules run.
- **A file of a kit's own that lists entities as a scene does** (an interface screen) takes the same renames through `SceneFormat.renameComponents(file, hooks: context.migrations)` as it is read. One that names components some other way renames them itself; a tool that keeps the engine's component names finds the engine's own renames in `SceneFormat.renamedComponents` and `SceneFormat.renamedFields`.

## Who uses it

Games don't depend on this package directly: `just_game_engine` re-exports what a game uses (`SceneFormat`, `TimelineFormat`, `MigrationHooks`, the prefab, animator and material files; the 3-D material names from `just_game_engine_3d.dart`). The migration steps are internal: tools migrate through `SceneFormat.migrate` and `TimelineFormat.migrate`. The project files (`TagsFile`, `PhysicsLayersFile`) and the editor's heartbeat (`EditorHeartbeat`: the editor writes it, `just` reads it) are reached from this package.
