## 0.4.1

Screen effects that glow, for just_game_engine 2.2.0's screen materials.

### Added

- Three effects for 2-D materials of the `screen` kind (`Material2DEffects`): `aberration` (Chromatic aberration: `amount`, px), `bloom` (`amount`, `threshold`, `radius` px) and `grain` (Film grain: `amount`, `size` px). Additive: a file that does not use them reads and saves as before.

## 0.4.0

Animator graph format 3, for the Animator (`just_animator_editor`): Unity's layers, sub-state machines, transition settings and state behaviours, and Unreal's conduits, state aliases, notifies, montages and root motion. All of it optional and additive: a graph that uses none of it is written as version 1 or 2, byte for byte as before.

### Added

- **Animator graph format 3** (`AnimatorGraph.formatVersion` is 3):
  - `AnimatorLayer` (`AnimatorGraph.layers`): a machine over the base layer, by `weight` or `weightParam`, `override` or `additive` (`AnimatorLayerBlending`), through an `AnimatorMask` of bones; or a `slot`, which runs no states and plays the actions game code starts on it. `allLayers`, `layerAt`, `withLayer`, `withBase`, `baseLayerName`.
  - `AnimatorGraph.rootMotion` (`AnimatorRootMotion`: a `bone`, and `AnimatorRootMotionMode.horizontal` or `full`): the graph's 3-D clips move the character by how far that bone travels.
  - `AnimatorMachine`: a machine's states, sub-machines (`machines`), `conduits` (`AnimatorConduit`), `aliases` (`AnimatorAlias`, a scoped Any State), `entryTransitions` (`AnimatorEntryTransition`, conditional entry) and `comments` (`AnimatorComment`). The base layer's are the graph's own fields (`AnimatorGraph.base`). Paths lead through sub-machines (`Locomotion/run`: `resolve`, `stateAt`, `machineAt`, `allStates`); a name holding `/` is found whole first. `transitionsFrom` (priority, then listed order; muted ones left out, solo ones only while one is), `anyTransitions`, `aliasesCovering`, `entryOrder`, `entryName`, `renameAt`, `updateAt`, `validate`.
  - `AnimatorState`: `empty` (plays nothing, so the layers below show), `speedParam`, `cycleOffset` and `cycleOffsetParam`, `tags`, `events` (`AnimatorEvent`, `signal` to reach the engine's named signals), `windows` (`AnimatorWindow`, open for a stretch of the clip), `drivers` (`AnimatorDriver`: set, add, random or copy a parameter on entering or leaving) and `behaviours` (`AnimatorStateBehaviour`: game code registered by id, with its `params` — Unity's StateMachineBehaviour). `parameters`, `clips`, `renameParameters`, `mapClips`.
  - `AnimatorTransition`: `toExit`, `offset`, `durationMode` (`AnimatorDurationMode`), `curve` (`AnimatorCurve`), `mute`, `solo`, `exitEveryLoop` (Unity's per-loop exit time, opt-in), `interruption` (`AnimatorInterruption`; `legacy` is what a transition that doesn't say does, as before) with `orderedInterruption`, and `canTransitionToSelf`. `to` may name a sub-machine, a conduit or a path into a sub-machine.
  - `AnimatorBlendTree.mode` (`AnimatorBlendMode`): `simpleDirectional`, `freeformDirectional` and `freeformCartesian` (gradient band interpolation), and `direct` (each motion weighted by its own `AnimatorBlendMotion.parameter`). A motion can hold a nested `tree`. `weightsOf`, `leaves` (`AnimatorBlendLeaf`: nested trees taken apart), `parameters`, `clips`, `renameParameters`, `mapClips`.
  - `AnimatorGraph`: `neededVersion` (the lowest version that holds it), `renameParameter` and `renameNode` (every reference and path follows), `mapClips`, `usedParameters`, `clips`; `validate` checks layers, machines, conduits, aliases, events, windows, drivers and that one layer at most plays timelines.
- **`AnimatorOverrideSet`** (`*.animoverride.json`, format 1): a graph's logic with other clips (`clips`, `clipFor`, `applyTo`), Unity's Animator Override Controller; `isOverrideSet`.
- **`AnimatorAction`** (`*.animaction.json`, format 1): a clip game code plays on a slot layer over what the states are doing — Unreal's montage: `speed`, `fadeIn`, `fadeOut`, a default `slot`, `sections` (`AnimatorActionSection`: named stretches that go on to the `next`, or `loop`, for combos and holds), `events`, `windows` and `tags`. `state` (what it plays as), `sectionNamed`, `validate`, `isAction`.

- **Skeletons** (`lib/src/skeleton/`), for Rig Studio and the engine's retargeting:
  - `HumanoidBone`: VRM 1.0's 55 humanoid bones (15 required), each with its parent, body part (`HumanoidBodyPart`), side (`HumanoidSide`) and `mirror`.
  - `RigFile` (`<model>.rig.json`, format 1): which of a model's bones is each humanoid bone, its `root`, `forward` and `up` (`RigAxis`), a `base` rig it is laid over (`over`), and named `chains` of bones (`RigChain`: `name`, `start`, `end`, `ik`) for retargeting rigs that are not both humanoid; `sidecarOf`, `modelOf`, `chainNamed`, `missingRequired`, `validate`.
  - `HumanoidAutoMap`: a skeleton's humanoid bones found from its names (Mixamo, Unreal 5, VRoid, Unity, Rigify, Blender `.L`/`.R`) and its tree (`HumanoidAutoMapResult`).
  - `BoneMaskFile` (`.bonemask.json`, format 1): rules (`BoneMaskEntry`: a bone, a body part or a humanoid bone; a weight; recursive; a `blendDepth` ramp), a default weight, and the space a layer blends in (`BoneMaskSpace`).
  - `ClipRef`: a clip named across files — `[<model>#]<clip>[~mirror]`; `mirrorKey` and `isMirroredKey`.
  - `RigFile.expressions` (`RigExpression`: a named set of face shapes' weights — `happy`, `blink`), for a face shapes component.
  - `RigFile.springs` (`RigSpring`: a run of bones that swings — `stiffness`, `drag`, `gravity`, a hit `radius`) and `RigFile.colliders` (`RigCollider`: a ball, or a capsule with a `tail`, on a bone): VRM's spring bones.
  - `MirrorNames`: a bone's twin across the body from its name (`hand.L`, `LeftHand`, `J_Bip_L_Hand`, `L_hand`, …); `RigFile.mirror` pairs the ones whose names don't say (`mirrorOf`).
- **2-D skeletons** (`lib/src/skeleton2d/`): `Skeleton2DFile` (`.skeleton2d.json`, format 1) — `Bone2D`s (place, turn clockwise on screen, scale, shear, length), `Slot2D`s in draw order (bone, attachment, tint, `Slot2DBlend`), `Skin2D`s of `Attachment2D`s (`Attachment2DKind`: an atlas region; a mesh whose points sit in the slot's bone or are held by bones — `VertexWeight2D` — with picture places and triangles: a part that bends; a box: a hitbox outline; a flip-book of regions — `sequence`, `fps`, `imageAt`), named bone `groups` (for bone masks), `Ik2DConstraint`s, `mirror` pairs and `Clip2D`s (bone channels — `boneChannels2D`: rotate, x, y, scale, shear — as `Key2D`s eased linearly, stepped or along a Bézier; slots' attachments and tints; IK mixes; events; the draw order — `drawOrder`; `copyWith`); `twinOf` (mirror pairs, else `.L`/`.R`-style names) and `mirroredClip`; `validate`.
- `AnimatorMask.asset` (a bone mask file) and `AnimatorMask.meshSpace`; `AnimatorAction.mask`. Graph format 3 and action format 1 hold them: no format change.
- **Mirrored clips**: `mirror` on `AnimatorState` (`playedClip`, `playedClips`), `AnimatorBlendMotion` and `AnimatorAction` plays the clip with left and right swapped (as `<clip>~mirror`); `AnimatorBlendTree.leaves(mirror:)` and `playedClips`, `AnimatorGraph.playedClips` (what a model has to have ready). Graph format 3 and action format 1 hold them.
- **Decal files** (`*.decal.json`, `DecalFile`, format 1): a mark laid on surfaces — a built-in `sprite` or a `texture` (and `normalTexture`), `size` and `rotation` ranges, `aspect`, `depth`, a tint and `opacity`, its own `roughness`, `metallic` and `normalStrength`, `lifetime`, `fadeIn` and `fadeOut`, the `angleFade` past which it leaves a surface, whether it is laid on moving things (`onMoving`), and whether it is projected onto what is drawn in its box rather than cut from its triangles where the engine can afford it (`projected`). Only what differs from the defaults is saved. `copyWith`, `validate`, `isDecalPath`.
- **Particle effect files** (`*.particles.json`, `ParticleEffectFile`, format 1): a 3-D effect's emitters (`ParticleEmitterSpec`: duration, loop, prewarm, delay, rate, rate over distance, `ParticleBurst`s, `ParticleShapeSpec`, ranges for lifetime, speed, size, aspect, turn, spin, colour and brightness — `ParticleRange` — colour, size and speed over life — `ParticleGradient`, `ParticleCurve` — gravity, drag, force, `ParticleNoiseSpec`, `ParticleCollisionSpec`, `ParticleSubEmitterSpec`s, `ParticleRenderSpec` with a `ParticleSheetSpec`, `minQuality`), a `ParticleLightSpec` and a cull distance. Only what differs from the defaults is saved. `length`, `validate`, `emitterNamed`, `isParticleEffectPath`. Every part has a `copyWith` (`ParticleEffectFile.copyWith(clearLight:)` takes the light away; a curve's or gradient's keys are put in time order), for the editor's particle window.
- **Particle extras** in the same format (1), each optional and saved only when used:
  - trails: `ParticleEmitterSpec.trail`, a `ParticleTrailSpec` — how long its points last, how far apart they are taken, the most kept, width and colour along its length, a built-in sprite or an image, and whether the particle is drawn too (`copyWith(clearTrail:)` takes it away). A trail's fade counts in `ParticleEffectFile.length`;
  - mesh particles: `ParticleRenderSpec.mesh`, a `ParticleMeshSpec` — a built-in mesh (`cube`, `chunk`, `shard`, `casing`, `ball`) in a colour, metalness and roughness of its own, or a model file's mesh by name in the model's material; whether they cast shadows; the axis they turn about (`copyWith(clearMesh:)` quads again);
  - collision with the world: `ParticleCollisionMode.world`, with `ParticleCollisionSpec.layers` (a physics layer mask). `validate` reports it on an emitter in the effect's own space;
  - soft particles: `ParticleRenderSpec.softness`, metres a quad fades over before what is behind it.

### Fixed

- `AnimatorAction.copyWith` kept the action's `mask`: any other change used to drop it.

### Deprecated

- `AnimatorGraph.usesVersion2`: use `neededVersion >= 2`.

## 0.3.0

### Breaking

- **Scene format 11**: every component's name ends in `Component`, tagged `2D` or `3D` when it has both versions; `SceneFormat.renamedComponents` lists the engine's, old name → new. Some fields are renamed too (`SceneFormat.renamedFields`): a field a 2-D/3-D twin also has takes the twin's name (a 2-D light's `colour` is `color` and its `castsShadows` `castShadows`), a sound's `is3d` is `is3D`, and a timeline trigger's `onEnter` and `onExit` are `enterAction` and `exitAction`. A scene older than v11 is renamed as it migrates: each component's `type` and fields, and what a prefab instance names (`overrides`, `addedComponents`, `removedComponents`), so prefab files migrate with their scenes (`PrefabFile.migrated`). The 2-D material values an entity's `overrides` key (on `Material2DComponent` and `ScreenMaterialComponent`) are keyed as 2-D material format 2 keys them: `tint.colour` is `tint.color`.
- **Timeline format 3**: a track keys a renamed component, and a renamed field, by its new name.
- **2-D material files are format 2** (`Material2DFile.formatVersion`): a colour value is keyed `color` (`tint.color`, `outline.color`, `dissolve.edgeColor`), as in a 3-D material file. A format 1 file (`colour`, `edgeColour`) still reads, its values renamed as it loads (`Material2DFile.format1Names`), and is written as format 2. The colour effects' editor category is `color`.
- **The migration steps are internal.** `V0ToV1` … `V10ToV11`, `SceneMigration`, `SceneMigrations`, `TimelineV1ToV2`, `TimelineV2ToV3`, `TimelineMigration`, `TimelineFormat.chain` and `MigrationRun` are no longer exported: migrate through `SceneFormat.migrate` and `TimelineFormat.migrate`. The engine's renames of format 11 are `SceneFormat.renamedComponents` and `SceneFormat.renamedFields`.
- Renamed, old → new:
  - `MaterialFile`, `MaterialKind`, `MaterialAlpha`, `MaterialUv` → `Material3DFile`, `Material3DKind`, `Material3DAlpha`, `Material3DUv` (file `material_3d_file.dart`), the twins of `Material2DFile` and `Material2DKind`. The `*.material.json` format is unchanged (format 1).
  - `MaterialFile.isMaterialPath` → `Material3DFile.isMaterial3DPath`, beside `Material2DFile.isMaterial2DPath`.
  - `MigrationResult` → `SceneMigrationResult`, what `SceneFormat.migrateWithReport` returns: it is a scene's, and the old name clashed with just_database's.
  - `Material2DValue.colour` → `Material2DValue.color`, and `Material2DFile.colour(key)` → `color(key)`.
  - `TagsFile.parse` → `TagsFile.read`, and `PhysicsLayersFile.parse` → `PhysicsLayersFile.read`: they take decoded JSON, and every other `parse` takes text.
  - `LayerEntry` → `PhysicsLayerEntry`: a physics layer, beside map and render layers.
  - `PrefabExpander.apply` → `PrefabExpander.applyChanges`, unlike `PrefabApply.apply` (an instance into its prefab file).
  - `PrefabExpander.collapseScene` → `PrefabCollapse.collapseScene`: collapsing is in one place.
- `PrefabInstance.addedComponents` is keyed by the entity a component goes on — `Map<String, List<Map<String, dynamic>>>`, one component of each type per entity — not by a `'target|type'` string. `PrefabInstance.added(target)` and `PrefabInstance.addedKey` are gone: read `addedComponents[target]`. The saved form is unchanged.
- `SceneMigrationResult.migrated` is a field the constructor takes (`migrated:`), not worked out from the versions: a scene of the current version can change too (see Added).
- Every `versionOf` takes a `Map`: `SceneFormat`, `TimelineFormat`, `AnimatorGraph`, `TagsFile` and `PhysicsLayersFile` took a `Map<String, dynamic>`, as the prefab and material files did not.

### Added

- **A package's renamed components are applied on every load, whatever the file's version.** `MigrationHooks.renamedTypes` ran only in the step from v10 to v11, so a scene saved at format 11 never saw a kit's later rename, and stopped loading. Now `SceneFormat.migrate` renames, after the steps and at any version, each component, what a prefab instance names and what the timelines a scene keeps inline key; `PrefabFile.migrated` does the same for a prefab file, and `TimelineFormat.migrate` for each track of a timeline. Renames chain (`A → B`, later `B → C`: both load as `C`); names that loop are a `StateError`. README, "Renaming a saved component", says how a kit uses it.
- `MigrationHooks.renamedFields`: a package's renamed fields, by component (its name now), old name → new, applied with its renamed types — to a component's fields, keeping their order, to the fields a prefab instance changes, and to the field a track keys.
- `SceneFormat.renamedComponents` and `SceneFormat.renamedFields`: the engine's renames of format 11, for a tool that keeps component names outside a scene (a mesh library's shapes).
- `SceneFormat.renameComponents(json, hooks:)`: what every load does after the steps — a package's renames, and inline timelines brought up to date — for any file that lists entities as a scene does (an interface screen's `.ui.json`), whatever its version.
- `TagsFile.toJson`, `PhysicsLayersFile.toJson` and `PhysicsLayerEntry.toJson`: the project files written as the engine writes them, so the engine can read and write both through this package rather than parse them again.
- `EditorHeartbeat`: the editor's heartbeat file (`.dart_tool/just_core_cli/editor.lock`), its beat interval and stale time, its text (`encode`, `decode`) and `isStale(now)`. The editor writes it and `just_game_engine_cli` reads it through this one class; each kept the path and the timings in a constant of its own. The file is now JSON, `{"pid", "beat"}`, the beat written into it: `decode` reads a file without one (an older editor's bare process ID) by when it was last written, as before.
- `PrefabNode.copy`.
- A dependency on `meta`, for `@internal`.

### Changed

- `SceneFormat.migrate` returns the input itself only when nothing changes; a current scene that names a package's renamed component comes back renamed, as a copy, with `SceneMigrationResult.migrated` true. A timeline a scene keeps inline is brought to the current timeline format whatever the scene's version.
- `TimelineFormat.migrate` renames a package's components and fields in the tracks of a current timeline too, returning the input itself when there are none.
- `PrefabFile.migrated` runs the migration whatever the prefab's scene format, so a current prefab takes a package's renames, and returns the file itself when nothing changed. It also brings what the file's instances of other prefabs change up to date, not only its components.
- `TagsFile.read` reads a tag listed twice once, the first time, as the engine keeps it.
- `PrefabExpander.expandScene` and `PrefabCollapse.collapseScene` make each prefab once per call, however many instances place it, and give each instance copies of its own.
- `lib/src` has one folder per feature, each with a barrel, in layers (`foundation`; `material`, `animator`, `project`, `migration`; `timeline`; `scene`; `prefab`), with no import loop between them, and what no barrel exports is `@internal`. The scene steps are a file each (`scene/migrations/`), the animator graph, the project files and the prefab files are split by subject, and `MigrationHooks` moved to `migration/`. Code that imports the public library sees no change beyond the names above.
- `Material2DParam.animatable` says what it means: the game changes such a value per entity from code, and a number or a pair also from the Timeline.

### Fixed

- Applying an instance that deleted a nested prefab instance (`PrefabApply.apply`) wrote "the nested instance removes its own top" instead of removing it. Every later expansion of that prefab threw `StateError`, and no scene placing it would load. Apply now removes the nested instance with what is under it, and a file written that way before reads with the instance gone (`PrefabExpander`).
- A prefab whose components are in a newer scene format (`sceneFormat` above `SceneFormat.current`) is refused with `UnsupportedFormatVersionException`, instead of being read, and saved again, as current. A `sceneFormat` that is not a whole number from 0 up is a `FormatException`; it was truncated.
- A v10 scene's inline timelines came out of migration still at timeline format 2, so a package's renamed components never reached their tracks, and the next save made the old names permanent. They are brought to the current timeline format with the packages' renames, in a scene's components and in what its prefab instances change and add.
- `MaterialChain` refused a chain of exactly `maxDepth` (16) parents, saying it had more.
- A field scene format 11 renames moved to the end of its component, and the old key stayed beside the new one when a file had both. A renamed field keeps its place now, and the stale key goes.
- A `PrefabInstance` built in code with added components no longer throws a `RangeError` when written (`toJson`): they are filed by target now, with no key to take apart.
- A layered `Material3DFile` with an empty layer slot (`""`, a vertex colour's channel left empty, as the editor saves it) is no longer refused: `validate()` takes the slot for no layer and only says a layered material has none when every slot is empty, and `paths` leaves the slot out.

### Removed

- `PrefabInstance.added` and `PrefabInstance.addedKey` (see Breaking).
- The exports of the migration steps, `MigrationRun` and `TimelineFormat.chain` (see Breaking).

## 0.2.0

- **Scene format 10** (`V9ToV10`, a step that changes nothing): a scene entry may place a prefab.
- **Prefab files**: `PrefabFile` (`*.prefab.json`, format 1: one entity at the top, ids of letters and digits, parents before children), `PrefabEntity`, `PrefabInstance` (overrides, removed entities, added and removed components, names), `PrefabOverride`; `PrefabExpander` (`expand`, `apply`, `expandScene`, `collapseScene`, `pathsIn`), `PrefabCollapse.diff` and `PrefabApply` for an editor's round trip.
- **Material files**: `MaterialFile` (`*.material.json`, format 1): lit or layered, colours, five maps, tiling, natural, metre or world texture coordinates, up to four layers; transparency (`MaterialAlpha`: opaque, cutout with `alphaCutoff`, or blend, where `opacity` counts), occlusion strength, and the maps moved (`offset`) and turned (`rotation`).
- **2-D material files**: `Material2DFile` (`*.material2d.json`, format 1) for sprites, shapes and tile layers, or the whole frame (`Material2DKind.screen`). Effects are switches with values (`Material2DEffects`: wave, scroll, palette swap, gradient map, greyscale, tint, flash, normal map, emissive, dissolve, shine, outline, glow, drop shadow, and for the screen pixelate, CRT, colour grade, scanlines, vignette), each value found by key (`flash.amount`), typed and ranged (`Material2DParam`, `animatable` for those the game may change as it runs). A normal map is read green up (OpenGL) unless `normalMap.directX` says green down. It is read strictly: an effect or value it does not know is a `FormatException`.
- **Material variants**: a 3-D or 2-D material may name a `parent` and keep only what it changes (`overrides`; a 2-D variant may also turn a parent's effect off). `MaterialChain.resolve3D` and `resolve2D` lay each file over its parents and say when one is missing or they loop; `resolve`, `withEdit` (given what was shown, a value set equal to the file's own default still counts as the variant's), `withoutOverride`, `withValue` and `withoutEffectOverride` are what an editor needs.

## 0.1.0

The first release: the Just Game Engine's saved file formats as a pure Dart package, with no Flutter, `dart:ui` or `dart:io`. The engine, the editor and the `just` command-line tool all read and migrate files with it, and `just_game_engine` re-exports all of it.

- **Scenes:** `SceneFormat` (format 9) brings a `*.scene.json` from any older format up to date in memory. `SceneMigrations.chain` holds the steps `V0ToV1` to `V8ToV9`, and `SceneFormat.migrateWithReport` says what changed: `MigrationNote`s, and the entities whose sprite sheet needs exporting as an atlas. Packages bring their own components forward through `MigrationHooks`.
- **Timelines:** `TimelineFormat` (format 2) for `*.timeline.json` files and the timelines a scene keeps inline.
- **Animator graphs:** `AnimatorGraph` reads and writes `*.animator.json`: states, transitions, conditions and parameters, plus crossfades and 1-D and 2-D blend trees (format 2). A graph is written as format 1 unless it uses either. `validate()` lists everything wrong with a graph.
- **New scenes and the scene list:** `SceneStarters` (the 2-D and 3-D scenes a new level starts from), `SceneManifest` (`scenes.json`) and `SceneNames` (the naming rules).
- **Project files:** `TagsFile` and `PhysicsLayersFile` read `assets/project/tags.json` and `assets/project/physics.json` as the engine does.
- **Errors:** a file newer than this package reads throws `UnsupportedFormatVersionException`. A broken one throws a `FormatException` naming the file or the migration step: a version that is not a whole number, or a value of the wrong type. `UnsupportedFormatVersionException` is a `FormatException` too, so one `on FormatException` catches both.
- Migrated scenes and timelines, and the starter scenes, are typed as `jsonDecode` types a file, so they can be edited in place.
