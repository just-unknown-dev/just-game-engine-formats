/// The editor's heartbeat file: `.dart_tool/just_core_cli/editor.lock`.
library;

import 'dart:convert';

/// The editor's sign that it has a project open: a file at [path] it
/// writes as it starts and again every [interval] while it runs. The
/// editor holds the scenes in memory and saves them over the files, so the
/// `just` commands that write scenes wait while the file is fresh.
///
/// A heartbeat, not a lock a live process holds: after a crash or a hot
/// restart the file is left behind, and it goes stale on its own,
/// [staleAfter] past its last beat.
///
/// The one contract between the writer (just_game_engine_editor's
/// `EditorPresence`) and the reader (just_game_engine_cli's
/// `JustProject.editorIsOpen`): both go through this class, so they agree
/// on the file, its text and when it is stale.
final class EditorHeartbeat {
  /// A beat at [beatAt] from the editor running as process [pid].
  const EditorHeartbeat({required this.beatAt, this.pid});

  /// The file, from the project's root. In `.dart_tool/`, which git never
  /// sees and `flutter clean` may remove: it holds nothing worth keeping.
  static const String path = '.dart_tool/just_core_cli/editor.lock';

  /// How often the editor writes it.
  static const Duration interval = Duration(seconds: 5);

  /// How long after its last beat the editor counts as gone: six missed
  /// beats.
  static const Duration staleAfter = Duration(seconds: 30);

  /// When the editor wrote it.
  final DateTime beatAt;

  /// The editor's process ID; null when the file does not say.
  final int? pid;

  /// The file's text: `{"pid": 1234, "beat": "2026-11-06T09:30:00.000Z"}`,
  /// the beat in UTC.
  String encode() =>
      jsonEncode({'pid': ?pid, 'beat': beatAt.toUtc().toIso8601String()});

  /// Reads [text], the file's contents, which was last written at
  /// [modified].
  ///
  /// The beat is the one the text holds. Text without one is read with
  /// [modified] as its beat: the bare process ID editors before this file
  /// held JSON wrote (they touched the file for each beat), and text caught
  /// half-written. Never throws.
  static EditorHeartbeat decode(String text, {required DateTime modified}) {
    Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      json = null;
    }
    final beat = switch (json) {
      {'beat': final String beat} => DateTime.tryParse(beat),
      _ => null,
    };
    final pid = switch (json) {
      {'pid': final int pid} || final int pid => pid,
      _ => null,
    };
    return EditorHeartbeat(beatAt: beat ?? modified, pid: pid);
  }

  /// Whether, as of [now], the editor that wrote this has gone: its beat
  /// is [staleAfter] old or more. A beat that far ahead of [now] is stale
  /// too: the clock was set back since, and a running editor writes a new
  /// one within [interval].
  bool isStale(DateTime now) => now.difference(beatAt).abs() >= staleAfter;
}
