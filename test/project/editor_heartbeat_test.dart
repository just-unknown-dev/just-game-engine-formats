// editor.lock: written as the editor writes it, read in every form a file
// has, and stale on its own.

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime.utc(2026, 11, 6, 9, 30);

  test('lives in the tools\' scratch folder, beating well inside its '
      'stale time', () {
    expect(EditorHeartbeat.path, '.dart_tool/just_core_cli/editor.lock');
    expect(
      EditorHeartbeat.interval * 2,
      lessThanOrEqualTo(EditorHeartbeat.staleAfter),
    );
  });

  test('written as JSON, the beat in UTC, and read back the same', () {
    final local = DateTime(2026, 11, 6, 9, 30, 15);
    final beat = EditorHeartbeat(beatAt: local, pid: 4242);
    final text = beat.encode();
    expect(text, contains('"pid":4242'));
    expect(text, contains('"beat":"${local.toUtc().toIso8601String()}"'));
    final back = EditorHeartbeat.decode(text, modified: now);
    expect(back.pid, 4242);
    expect(back.beatAt.isAtSameMomentAs(local), isTrue);
    expect(back.beatAt.isUtc, isTrue);
    expect(
      EditorHeartbeat.decode(
        EditorHeartbeat(beatAt: now).encode(),
        modified: now,
      ).pid,
      isNull,
    );
  });

  test('the beat a file holds wins over when it was written', () {
    final old = now.subtract(const Duration(minutes: 5));
    // Copied somewhere just now, say: the beat inside is the old one.
    final copied = EditorHeartbeat.decode(
      EditorHeartbeat(beatAt: old, pid: 7).encode(),
      modified: now,
    );
    expect(copied.beatAt, old);
    expect(copied.isStale(now), isTrue);
  });

  test('a file without a beat beats when it was written: an older '
      "editor's bare process ID, or text caught half-written", () {
    final modified = now.subtract(const Duration(seconds: 2));
    final older = EditorHeartbeat.decode('1234', modified: modified);
    expect([older.pid, older.beatAt], [1234, modified]);
    for (final text in ['', '{"pid":', 'not json', '[]', '{"beat": 3}']) {
      final read = EditorHeartbeat.decode(text, modified: modified);
      expect(read.beatAt, modified, reason: text);
      expect(read.isStale(now), isFalse, reason: text);
    }
    final noBeat = EditorHeartbeat.decode('{"pid": 9}', modified: modified);
    expect([noBeat.pid, noBeat.beatAt], [9, modified]);
    final badBeat = EditorHeartbeat.decode(
      '{"pid": "9", "beat": "yesterday"}',
      modified: modified,
    );
    expect([badBeat.pid, badBeat.beatAt], [null, modified]);
  });

  test('stale once its last beat is staleAfter old, or that far ahead', () {
    bool staleAt(Duration age) =>
        EditorHeartbeat(beatAt: now.subtract(age)).isStale(now);
    expect(staleAt(Duration.zero), isFalse);
    expect(staleAt(EditorHeartbeat.interval), isFalse);
    expect(
      staleAt(EditorHeartbeat.staleAfter - const Duration(seconds: 1)),
      isFalse,
    );
    expect(staleAt(EditorHeartbeat.staleAfter), isTrue);
    expect(staleAt(const Duration(hours: 1)), isTrue);
    // Ahead: a little is a clock tick, far is a clock set back.
    expect(staleAt(-const Duration(seconds: 1)), isFalse);
    expect(staleAt(-EditorHeartbeat.staleAfter), isTrue);
    // Any time zone: one instant.
    expect(
      EditorHeartbeat(beatAt: now.toLocal()).isStale(now.toUtc()),
      isFalse,
    );
  });
}
