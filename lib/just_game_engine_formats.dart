/// The Just Game Engine's saved file formats, in pure Dart.
///
/// Everything here reads and writes plain JSON maps — no Flutter, no
/// `dart:ui`, no `dart:io` — so the engine, the editor and the `just`
/// command-line tool all migrate and check files with the same code:
///
/// - [SceneFormat]: the scene format's version and its migration chain
///   ([SceneMigrations]), with the packages' own rules as [MigrationHooks].
/// - [TimelineFormat]: the same for timelines.
/// - [AnimatorGraph]: the `.animator.json` state machine.
/// - [Material2DFile]: a `.material2d.json` effect stack that 2-D sprites,
///   shapes and screens draw with.
/// - [Material3DFile]: a `.material.json` that 3-D shapes and models draw
///   with.
/// - [MaterialChain]: a material variant with its parent files laid under
///   it, 2-D or 3-D.
/// - [PrefabFile]: a `.prefab.json` scenes and other prefabs place as an
///   instance ([PrefabInstance]), made into entities by [PrefabExpander]
///   and worked back out by [PrefabCollapse].
/// - [UnsupportedFormatVersionException]: a file newer than this version
///   reads.
/// - [SceneStarters], [SceneManifest] and [SceneNames]: what a new level
///   starts from, the play order in `scenes.json`, and the naming rules.
/// - [TagsFile] and [PhysicsLayersFile]: the project's tags and physics
///   layers, read as the engine reads them.
///
/// `just_game_engine` re-exports all of it, so a game imports the engine as
/// before.
library;

export 'src/animator/animator_graph.dart';
export 'src/foundation/unsupported_format_version.dart';
export 'src/material/material_2d_file.dart';
export 'src/material/material_chain.dart';
export 'src/material/material_3d_file.dart';
export 'src/prefab/prefab_apply.dart';
export 'src/prefab/prefab_expander.dart';
export 'src/prefab/prefab_file.dart';
export 'src/project/project_files.dart';
export 'src/scene/migration_hooks.dart';
export 'src/scene/scene_format.dart';
export 'src/scene/scene_manifest.dart';
export 'src/scene/scene_migrations.dart';
export 'src/scene/scene_starters.dart';
export 'src/timeline/timeline_format.dart';
