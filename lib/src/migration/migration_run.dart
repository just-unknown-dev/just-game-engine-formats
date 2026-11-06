library;

import 'package:meta/meta.dart';

import 'migration_hooks.dart';
import 'migration_note.dart';

/// One migration in progress: the hooks it runs with and what it finds.
/// Handed to every step, so two migrations never share what they found.
@internal
final class MigrationRun {
  /// A run with [hooks] and nothing found yet.
  MigrationRun(this.hooks);

  /// The package rules this run applies on top of the engine's own.
  final MigrationHooks hooks;

  /// Entities whose old animated sprite had no atlas to point at (v2 → v3);
  /// their sheet needs exporting as an atlas before they animate again.
  final List<String> needsAtlas = [];

  /// What the steps noticed.
  final List<MigrationNote> notes = [];
}
