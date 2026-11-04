# Contributing to Just Game Engine Formats

Thank you for your interest in contributing to **Just Game Engine Formats**. Bug fixes, features, tests and documentation are all welcome.

---

## Table of Contents

- [Code of Conduct](#code-of-conduct)
- [Reporting Bugs and Suggesting Features](#reporting-bugs-and-suggesting-features)
- [Development Setup](#development-setup)
- [Packages That Use This One](#packages-that-use-this-one)
- [How the Package Fits Together](#how-the-package-fits-together)
- [Adding a Format Version](#adding-a-format-version)
- [Running the Tests](#running-the-tests)
- [Coding Guidelines](#coding-guidelines)
- [Submitting a Pull Request](#submitting-a-pull-request)
- [Commit Message Convention](#commit-message-convention)
- [License](#license)

---

## Code of Conduct

This project follows our [Code of Conduct](CODE_OF_CONDUCT.md). By taking part you agree to its terms. Please report unacceptable behaviour to the maintainers.

---

## Reporting Bugs and Suggesting Features

Before opening an issue, search the [existing issues](https://github.com/just-unknown-dev/just-game-engine-formats/issues) and check that the problem happens on the latest version.

A bug report should have:

- a clear title;
- steps to reproduce, and what you expected instead of what happened;
- the version of this package (or of `just_game_engine`, which re-exports it) and the output of `dart --version`;
- the file, or the smallest part of it that shows the problem, with its version key: `version` for a scene or an animator graph, `formatVersion` for a timeline, a prefab or a material. Take out anything you don't want to make public;
- for a migration bug, what `SceneFormat.migrateWithReport` gave back: the scene and its `notes` (`example/just_game_engine_formats_example.dart` prints them);
- where it happened: the engine loading a scene, the editor, or `just upgrade`, `just game scene migrate`, `just game migrate` or `just game check`. All of them run this package's code, so two of them disagreeing about the same file is a bug too;
- which packages add migration rules (`MigrationHooks`) to your engine. A kit's components are brought forward by the kit's own rules.

A scene that migrates correctly but loads wrongly belongs in [just_game_engine](https://github.com/just-unknown-dev/just-game-engine/issues): its `SceneLoader` and component codecs read the migrated JSON. A kit's component brought forward wrongly by that kit's rules belongs to the kit. How `just` rewrites files on disk (locking, rollback, refusing while the editor is open) belongs in [just_game_engine_cli](https://github.com/just-unknown-dev/just-game-engine-cli/issues); what the rewritten file holds belongs here.

For a feature, open an issue labelled **`enhancement`** that describes the problem it solves and how it should behave. The package's scope is the engine's saved files as plain JSON: scene and timeline versions and their migrations, the animator graph, prefab files, 2-D and 3-D material files, the starter scenes, the scene list and scene names, and the project's tag and physics-layer files. Loading them into a world is `just_game_engine`'s job, editing them is the editor's, and rewriting them on disk is `just_game_engine_cli`'s. A new format version changes every game's saved files and needs the engine, the editor and `just` to follow, so open the issue first and agree the approach before you write it.

---

## Development Setup

| Tool | Minimum version |
|------|-----------------|
| Dart | 3.11.0 |

This is a pure Dart package: you don't need Flutter to work on it or to run its tests.

```bash
git clone https://github.com/just-unknown-dev/just-game-engine-formats.git just_game_engine_formats
cd just_game_engine_formats
dart pub get
dart test
```

If you're working from the Just engine monorepo, run every command from `packages/just_game_engine_formats`.

`dart run example/just_game_engine_formats_example.dart` migrates a v5 scene, prints its notes, and prints a new 2-D starter scene.

---

## Packages That Use This One

The package has no dependencies besides its dev tools (`lints`, `test`, and a floor for `test`'s own `frontend_server_client`, explained in `pubspec.yaml`), so there is nothing to override here. The work goes the other way: these packages depend on it.

- `just_game_engine` re-exports it, so games never import it directly. The engine's barrels that re-export it (`lib/src/scenes/scenes.dart`, `lib/src/ecs/ecs.dart`, `lib/src/timeline/timeline.dart`, `lib/src/animation/animation.dart`, `lib/src/graphics/graphics.dart`, and `lib/just_game_engine_3d.dart` for the 3-D material names) use `show` lists: a new public name reaches games only once it is added there.
- `just_game_engine_cli` uses it for `just create` (its `create` hook), `just game scene`, `just game migrate` (which `just upgrade` runs) and `just game check`.
- `just_platformer_kit`, `just_sprite_editor` and `just_ui_editor` list it in their pubspecs too.

To try a change in one of them, check that package out next to this repository and add a `pubspec_overrides.yaml` to its root:

```yaml
# pubspec_overrides.yaml: local only, never commit it.
dependency_overrides:
  just_game_engine_formats:
    path: ../just_game_engine_formats # your clone of this repository
```

Then run `flutter pub get` there (`dart pub get` for `just_game_engine_cli`). Delete the file or the entry to go back to the published version. If your change means work in those packages, say so in the pull request: this package is released first, and they follow.

---

## How the Package Fits Together

| Folder | Contents |
|--------|----------|
| `lib/src/scene/` | `SceneFormat` and `SceneMigrations`, whose `chain` holds the steps `V0ToV1` to `V10ToV11`; `MigrationHooks`, `MigrationRun`, `SceneMigrationResult` and `MigrationNote`; `SceneStarters`, `SceneManifest` and `SceneNames` |
| `lib/src/timeline/` | `TimelineFormat` and its two steps, `TimelineV1ToV2` and `TimelineV2ToV3` |
| `lib/src/animator/` | `AnimatorGraph`: states, transitions, conditions, parameters and blend trees |
| `lib/src/prefab/` | `PrefabFile` (`PrefabEntity`, `PrefabInstance`, `PrefabOverride`), `PrefabExpander`, `PrefabCollapse` and `PrefabApply` |
| `lib/src/material/` | `Material3DFile` (`Material3DKind`, `Material3DAlpha`, `Material3DUv`), `Material2DFile` and its effects (`Material2DEffects`), and `MaterialChain`, which lays a material's parents under it |
| `lib/src/project/` | `TagsFile` (`assets/project/tags.json`) and `PhysicsLayersFile` (`assets/project/physics.json`) |
| `lib/src/foundation/` | `UnsupportedFormatVersionException`; and, not exported, `json_reading.dart`: `jsonCopy`, `readFormatVersion` and `readingJson` |
| `example/` | Migrating an old scene, and encoding a starter scene |
| `test/` | The tests, one file per area; `test/no_process_state_test.dart` guards `lib/` against process-wide state |

| File | Read by | Version key | Without the key | Current |
|------|---------|-------------|-----------------|---------|
| `*.scene.json` | `SceneFormat` | `version` | 0 | 11 |
| `*.timeline.json`, and timelines inside a scene | `TimelineFormat` | `formatVersion` | 1 | 3 |
| `*.prefab.json` | `PrefabFile` | `formatVersion` | 1 | 1 |
| `*.material.json` | `Material3DFile` | `formatVersion` | 1 | 1 |
| `*.material2d.json` | `Material2DFile` | `formatVersion` | 1 | 2 |
| `*.animator.json` | `AnimatorGraph` | `version` | `AnimatorGraph.formatVersion` | 2 |
| `assets/project/tags.json` | `TagsFile` | `version` | `TagsFile.formatVersion` | 1 |
| `assets/project/physics.json` | `PhysicsLayersFile` | `version` | `PhysicsLayersFile.formatVersion` | 1 |

A few rules hold the package together. Keep them:

- **Saved files must keep loading.** Games hold files written by older versions, and `SceneFormat.migrate` must bring any of them, from v0 on, up to `SceneFormat.current`. Never remove, reorder or renumber a step in `SceneMigrations.chain` or `TimelineFormat.chain`.
- **A change to what is saved is a new step.** When an old file would otherwise be misread (a field renamed, moved or split, a default changed), add a step and raise the version: see [Adding a Format Version](#adding-a-format-version). A new optional field whose absence means what it meant before needs no step.
- **A step runs once per file.** A scene saved at the current version never goes through the older steps again. A fix to a shipped step only helps files not yet saved past it; files already saved need a new step.
- **A migration keeps what the file meant.** When a default changes, the step writes the old default into files that left it out, as `V8ToV9` does for every body setting, so the game plays the same. When a step has to drop or guess something, it says so with a `MigrationNote` in `run.notes`; `just game scene migrate` and the editor show them.
- **Newer files are refused, never guessed at.** A version above what this package reads throws `UnsupportedFormatVersionException`, which is a `FormatException`: `SceneFormat.migrate`, `TimelineFormat.ensureSupported`, `AnimatorGraph.fromJson`, `TagsFile.parse` and `PhysicsLayersFile.parse` all do. A file read anyway and saved again would lose what the newer format added. Keep this for any new versioned file.
- **Broken files are a `FormatException`, never a crash.** A version that is not a whole number from 0 up is refused by `readFormatVersion`, which every `versionOf` uses. A value of the wrong type, where a migration step or a reader casts it, becomes a `FormatException` naming the step or the file, through `readingJson`. `just` and the editor catch `FormatException` to report a file they can't read, and anything else stops them with "Unexpected error". A `problems()` list never throws: it reports what `parse` would refuse. Give a new reader or step the same treatment, and guard `toInt()` against infinity, which JSON reads `1e400` as.
- **Migration is a pure function of the JSON.** It never changes the caller's map: `SceneFormat` and `TimelineFormat` work on copies, and return the input itself when it is already current. It reads no clock, no random numbers and no files. That is why `just upgrade` writes, byte for byte, the scene the engine migrates as it loads.
- **What comes out is typed as `jsonDecode` types a file.** Each step's result, the package hooks' included, goes through `jsonCopy`, and so do the starters, so the caller can edit them in place. A step can build its output with plain literals; `test/json_typing_test.dart` checks the result.
- **Write the oldest version that holds the data, where a format allows it.** An animator graph is written as format 1 unless it uses a format 2 feature (`usesVersion2`), so a graph that doesn't need format 2 saves exactly as before.
- **Migration rules belong to one engine.** Packages add theirs to an engine's own `MigrationHooks` (`engine.context.migrations` in `just_game_engine`); `MigrationHooks.none` is frozen. `test/no_process_state_test.dart` fails on any static field under `lib/src` that is not `const`, unless its `_allowed` list names it with the reason it is safe.
- **The starters are what the engine writes.** `SceneStarters` holds the engine's components in their saved form, at `SceneFormat.current`; the editor's New Scene and `just game scene new` both write them. `just_game_engine_editor`'s `test/scene_starters_parity_test.dart` fails when a component gains a field or changes a default: update `scene_starters.dart` to match.
- **The project files mirror the engine.** `TagsFile` and `PhysicsLayersFile` read what the engine's own `TagLibrary` and `PhysicsLayers` read. Change both together, or `just game check` and the engine will disagree.

---

## Adding a Format Version

For a scene:

1. Add a step, `V11ToV12 extends SceneMigration`, to `lib/src/scene/scene_migrations.dart`, with `from` returning 11. `apply` gets a private copy of the scene and rewrites it in place; `SceneFormat` sets `version` after it.
2. Add the step to the end of `SceneMigrations.chain`, and raise `SceneFormat.current` to 12. `test/formats_test.dart` checks that the chain has one step for every version below `current`.
3. Let packages hook the new step. `MigrationHooks.perEntity` accepts every step from 1 to the last in the chain, and `MigrationHooks.perType` every step from 5, so the new step is accepted at once: call `run.hooks.perEntity(from)` and `run.hooks.perType(from)` in it, as `V10ToV11` does. `test/formats_test.dart` fails when a step that accepts hooks doesn't run them.
4. Update `SceneStarters` if the starters' components changed. `test/scene_manifest_test.dart` checks that a starter needs no migration.
5. Add a test that migrates a scene saved at the old version and checks the result, and the notes if the step adds any.
6. Update the version in the table in [README.md](README.md), and describe the step in [CHANGELOG.md](CHANGELOG.md), naming it as the `V10ToV11` entry does.

A timeline step works the same way: a `TimelineMigration` at the end of `TimelineFormat.chain`, and `TimelineFormat.current` raised. Packages' timeline rules (`MigrationHooks.perTrack`) run only in `TimelineV1ToV2` today.

---

## Running the Tests

Run every command from the repository root. `test/no_process_state_test.dart` reads `lib/src` from disk and expects that working directory.

```bash
# The whole suite.
dart test

# One file.
dart test test/scene_migration_test.dart

# On the web, compiled to JavaScript and to WebAssembly (Chrome; or -p node).
dart test -p chrome
dart test -p chrome -c dart2wasm
```

The package runs on the web, so a change that touches numbers or types should pass there too: on the web an integral double is an `int`, and only Wasm keeps them apart as the VM does. `test/no_process_state_test.dart` reads files, so it is `@TestOn('vm')` and skipped in a browser.

There is no `dart_test.yaml` and there are no test tags.

**Tests in other packages.** Most step-by-step migration tests live in `just_game_engine`, which also loads the migrated scenes: `test/scene_migration_test.dart`, `test/camera_migration_test.dart`, `test/migration_v6_test.dart`, `test/migration_hooks_test.dart`, `test/physics_body_settings_test.dart` and `test/component_codec_test.dart`, among others. `just_game_engine_cli`'s `test/scene_test.dart` and `test/migrate_test.dart` cover `just game scene` and `just game migrate` (which `just upgrade` runs). After changing a step, a starter or a reader, run those against your checkout (see [Packages That Use This One](#packages-that-use-this-one)).

**Writing tests.** Write the old JSON in the test as a plain map, run it through `SceneFormat.migrate` or `SceneFormat.migrateWithReport`, and check the fields that changed. Where it matters, check that the input map is unchanged, as `test/formats_test.dart` does. For a reader, add a test that reads JSON written before your change.

---

## Coding Guidelines

- **Formatting.** The whole package is in `dart format`'s style: `dart format --output=none --set-exit-if-changed .` must pass. Format the files you change with `dart format <files>`.
- **Line endings.** Some files use CRLF and some LF. Keep each file's line endings as they are.
- **Analysis.** `dart analyze` must report no issues at all: no errors, warnings or infos. The rules are in `analysis_options.yaml`: `package:lints/recommended.yaml`.
- **Pure Dart.** Nothing under `lib/` may import Flutter, `dart:ui` or `dart:io`: `just` compiles this package into a native tool, and the engine runs it on every platform, the web included. Today `lib/` imports only `dart:convert` and `dart:math`.
- **No process-wide state.** Per-engine rules live in that engine's `MigrationHooks`, and what one migration finds in its `MigrationRun`.
- **Documentation.** Give every public API you add a `///` doc comment. Describe user-visible changes in [CHANGELOG.md](CHANGELOG.md), and update [README.md](README.md) when a format version or the public API changes.
- **Tests.** Add or update tests for any behaviour you change. A bug fix comes with a test that fails without it.
- **Dependencies.** The package has no runtime dependencies. Do not add one without discussing it in an issue first.
- **Structure.** Match the existing folders under `lib/src/`. Export new public API through `lib/just_game_engine_formats.dart`. Other code imports that library, not files under `lib/src/`.

---

## Submitting a Pull Request

1. Create a topic branch from `main`:
   ```bash
   git checkout -b fix/v8-to-v9-one-way-direction
   ```
2. Make your change, following the [Coding Guidelines](#coding-guidelines).
3. Check that everything passes:
   ```bash
   dart format <the files you changed>
   dart analyze
   dart test
   ```
   If you changed a step, a starter or a reader, also run the tests in `just_game_engine` and `just_game_engine_editor` named under [Running the Tests](#running-the-tests).
4. Commit with a [conventional commit message](#commit-message-convention).
5. Push to your fork and open a pull request against `main`. Say what changed and why. Name any format version it raises, and what it means for `just_game_engine`, the editor and `just_game_engine_cli`.
6. Answer review feedback.

Small pull requests are easier to review.

---

## Commit Message Convention

We use [Conventional Commits](https://www.conventionalcommits.org/):

```
<type>(<scope>): <short summary>
```

| Type | When to use |
|------|-------------|
| `feat` | New feature |
| `fix` | Bug fix |
| `docs` | Documentation only |
| `refactor` | Code change that neither fixes a bug nor adds a feature |
| `perf` | Performance improvement |
| `test` | Adding or updating tests |
| `chore` | Build process, tooling, dependencies |

Use the area as the scope: `scene`, `timeline`, `animator`, `project` or `foundation`. Mark a change that breaks the public API with `!` and a `BREAKING CHANGE:` footer, and say in the commit body when it raises a format version.

**Examples:**
```
fix(scene): keep a one-way collider's direction in V8ToV9
feat(animator): report a blend motion with a negative speed
docs(contributing): explain the migration rules
```

---

## License

By contributing to Just Game Engine Formats you agree that your contributions will be licensed under the [BSD-3-Clause License](LICENSE).
