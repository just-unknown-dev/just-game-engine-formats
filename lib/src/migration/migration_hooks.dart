/// What a package adds to the format migrations: its own old component
/// shapes and names brought forward.
library;

/// Rewrites a component's `fields` map in place.
typedef FieldMigration = void Function(Map<String, dynamic> fields);

/// Rewrites one component's v0 JSON to its v1 shape. Receives the component
/// map with `type` already read; must return `{type, fields}`.
typedef ComponentMigration =
    Map<String, dynamic> Function(Map<String, dynamic> component);

/// Rewrites one entity in place. [scene] is the whole file, for a migration
/// that has to look at — or add — other entities.
typedef EntityMigration =
    void Function(Map<String, dynamic> entity, Map<String, dynamic> scene);

/// Rewrites one track of a version-1 timeline for version 2. Returns the
/// track, changed or not, or null to drop it.
typedef TrackMigration =
    Map<String, dynamic>? Function(Map<String, dynamic> track);

/// The rules a package adds to the scene and timeline migrations, on top of
/// the engine's own — its old component shapes and names brought forward.
///
/// Each engine has its own (`engine.context.migrations`), filled by the
/// packages' extensions as they are installed; the engine's scene, prefab
/// and timeline loaders pass it to every migration. [none] adds nothing.
///
/// Most rules belong to one step of the scene format ([perEntity],
/// [perType], [v0Components], [targetPairs]) or of the timeline format
/// ([perTrack]), and run only on files older than it. A package's renamed
/// components and fields ([renamedTypes], [renamedFields]) are applied on
/// every load, whatever the file's version.
///
/// ```dart
/// context.migrations.perEntity(1).add((entity, scene) { ... });
/// context.migrations.perType(5)['KitComponent'] = (fields) { ... };
/// context.migrations.renamedTypes['KitComponent'] = 'Kit2DComponent';
/// ```
final class MigrationHooks {
  /// Empty hooks to add to.
  MigrationHooks() : _frozen = false;

  MigrationHooks._frozen() : _frozen = true;

  /// No rules: only the engine's own migrations run. Cannot be added to.
  static final MigrationHooks none = MigrationHooks._frozen();

  final bool _frozen;
  final Map<String, ComponentMigration> _v0Components = {};
  final Map<int, List<EntityMigration>> _perEntity = {};
  final Map<int, Map<String, FieldMigration>> _perType = {};
  final Map<String, (String, String, String)> _targetPairs = {};
  final List<TrackMigration> _perTrack = [];
  final Map<String, String> _renamedTypes = {};
  final Map<String, Map<String, String>> _renamedFields = {};

  // The last scene step a rule can be added to: v10 → v11. Every step from
  // 1 runs perEntity, and every step from 5 perType.
  // test/scene/migrations/scene_migration_test.dart holds it to the chain.
  static const int _lastStep = 10;

  /// v0 → v1: per component type, a rewrite of the component (already
  /// `{type, fields}`) — run instead of the engine's own rule for that type.
  Map<String, ComponentMigration> get v0Components =>
      _frozen ? const {} : _v0Components;

  /// Entity-level rules for the step from version [from] to [from] + 1
  /// (1 to the last step's, 10 today): one component becoming several, or
  /// moving to another entity. Run after the engine's own. Throws a
  /// [RangeError] for a step that takes none.
  List<EntityMigration> perEntity(int from) {
    RangeError.checkValueInInterval(from, 1, _lastStep, 'from');
    return _frozen ? const [] : _perEntity.putIfAbsent(from, () => []);
  }

  /// Per component type, a rewrite of its `fields` for the step from [from]
  /// (5 to the last step's, 10 today), run after the engine's own. Throws a
  /// [RangeError] for a step that takes none.
  Map<String, FieldMigration> perType(int from) {
    RangeError.checkValueInInterval(from, 5, _lastStep, 'from');
    return _frozen ? const {} : _perType.putIfAbsent(from, () => {});
  }

  /// v6 → v7: component type → (name field, tag field, target field), for a
  /// package's own name-else-tag pairs; added to the engine's four.
  Map<String, (String, String, String)> get targetPairs =>
      _frozen ? const {} : _targetPairs;

  /// Timeline v1 → v2: track-level rules, run after the engine's own.
  List<TrackMigration> get perTrack => _frozen ? const [] : _perTrack;

  /// A package's own renamed component types: old name → new.
  ///
  /// A package renames a saved component whenever it likes, so these are
  /// tied to no format version: every load applies them, whatever version
  /// a file is in. `SceneFormat.migrate` renames each component, what a
  /// prefab instance names (the components it changes, adds and takes off)
  /// and the components the timelines a scene keeps inline key;
  /// `PrefabFile.migrated` does the same for a prefab's entities; and
  /// `TimelineFormat.migrate` renames the component each track keys. A file
  /// saved with an old name loads with the new one, and is saved with it
  /// next time.
  ///
  /// Renames chain: with `A → B`, and later `B → C`, a file that saved
  /// either `A` or `B` loads as `C`, so keep the old entries when renaming
  /// again. Names that loop (`A → B`, `B → A`) are a [StateError] when a
  /// file is migrated.
  ///
  /// The scene step from v10 to v11 applies them too, with the engine's own
  /// renames of that step, so its [perEntity] rules see the new names;
  /// [perType] rules for any step, and [perEntity] rules for the steps
  /// before it, see the names the file had then.
  Map<String, String> get renamedTypes => _frozen ? const {} : _renamedTypes;

  /// A package's own renamed fields: by component type — its name now, as
  /// [renamedTypes] leaves it — old field name → new.
  ///
  /// Applied with [renamedTypes], on every load whatever the version: to a
  /// component's fields (in place, keeping their order; when the new name
  /// is there already the old one is dropped), to the fields a prefab
  /// instance changes, and to the field each timeline track keys. Renamed
  /// fields chain, and must not loop, as [renamedTypes] do.
  ///
  /// ```dart
  /// context.migrations.renamedFields['Pickup2DComponent'] = {'value': 'points'};
  /// ```
  Map<String, Map<String, String>> get renamedFields =>
      _frozen ? const {} : _renamedFields;
}
