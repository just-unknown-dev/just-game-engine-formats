/// The Just Game Engine's saved file formats, in pure Dart.
///
/// Everything here reads and writes plain JSON maps — no Flutter, no
/// `dart:ui`, no `dart:io` — so the engine, the editor and the `just`
/// command-line tool all migrate and check files with the same code:
///
/// - [SceneFormat]: the scene format's version and its migration, with the
///   packages' own rules as [MigrationHooks] — among them their renamed
///   components, applied on every load whatever a file's version.
/// - [TimelineFormat]: the same for timelines.
/// - [AnimatorGraph]: the `.animator.json` state machine.
/// - [Material2DFile]: a `.material2d.json` effect stack that 2-D sprites,
///   shapes and screens draw with.
/// - [Material3DFile]: a `.material.json` that 3-D shapes and models draw
///   with.
/// - [MaterialChain]: a material variant with its parent files laid under
///   it, 2-D or 3-D.
/// - [DecalFile]: a `.decal.json` 3-D decal — a mark laid on surfaces.
/// - [ParticleEffectFile]: a `.particles.json` 3-D particle effect — its
///   emitters and the light it gives off.
/// - [PrefabFile]: a `.prefab.json` scenes and other prefabs place as an
///   instance ([PrefabInstance]), made into entities by [PrefabExpander]
///   and worked back out by [PrefabCollapse].
/// - [UnsupportedFormatVersionException]: a file newer than this version
///   reads.
/// - [SceneStarters], [SceneManifest] and [SceneNames]: what a new level
///   starts from, the play order in `scenes.json`, and the naming rules.
/// - [TagsFile] and [PhysicsLayersFile]: the project's tags and physics
///   layers, read and written for the engine, the editor and `just` alike.
/// - [EditorHeartbeat]: the file the editor writes while it has a project
///   open, which `just` reads before it writes scenes.
/// - [ClipRef], [HumanoidBone] and [RigFile]: clips named across model
///   files (`path#clip`), the humanoid bone set, and a model's rig
///   (`<model>.rig.json`) that retargeting and bone masks read.
///
/// `just_game_engine` re-exports what a game uses, so a game imports the
/// engine as before.
library;

export 'src/animator/animator.dart';
export 'src/decals/decals.dart';
export 'src/foundation/foundation.dart';
export 'src/material/material.dart';
export 'src/migration/migration.dart';
export 'src/particles/particles.dart';
export 'src/prefab/prefab.dart';
export 'src/project/project.dart';
export 'src/scene/scene.dart';
export 'src/skeleton/skeleton.dart';
export 'src/skeleton2d/skeleton2d.dart';
export 'src/timeline/timeline.dart';
