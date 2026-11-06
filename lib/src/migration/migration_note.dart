library;

/// Something one migration step noticed that a person may want to know.
final class MigrationNote {
  /// A note from the step that starts at [fromVersion].
  const MigrationNote(this.fromVersion, this.message);

  /// The step: from this version to the next.
  final int fromVersion;

  /// What was noticed, as a sentence for a person to read.
  final String message;

  @override
  String toString() => 'v$fromVersion→v${fromVersion + 1}: $message';
}
