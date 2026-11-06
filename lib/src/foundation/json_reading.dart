/// Reading saved JSON: copies typed as `jsonDecode` types them, format
/// versions, and values of the wrong type as [FormatException]s.
///
/// Every format reads with these; no public library exports them.
library;

import 'package:meta/meta.dart';

/// A deep copy of [json] typed as `jsonDecode` types a decoded file: every
/// map a `Map<String, dynamic>` and every list a `List<dynamic>`, all of
/// them growable and writable.
///
/// Code that builds JSON with literals gets narrower types — a
/// `Map<String, double>`, a `const` map — which read the same but throw when
/// written to. A migrated or new scene goes through this before anyone else
/// sees it, so it can be edited like one just read from disk.
@internal
Map<String, dynamic> jsonCopy(Map json) => <String, dynamic>{
  for (final e in json.entries) '${e.key}': copyJsonValue(e.value),
};

/// A deep copy of a saved [value]: a map or a list copied as [jsonCopy]
/// copies one, anything else as it is.
@internal
Object? copyJsonValue(Object? value) => switch (value) {
  Map() => jsonCopy(value),
  List() => <dynamic>[for (final v in value) copyJsonValue(v)],
  _ => value,
};

/// [value] as a whole number, or null for none — and for infinity, which
/// JSON reads `1e400` as and no `int` can hold.
@internal
int? finiteInt(num? value) =>
    value != null && value.isFinite ? value.toInt() : null;

/// The format version [json] declares under [key]; [missing] when it
/// declares none.
///
/// Throws a [FormatException] when the value is not a whole number from 0
/// up — a string, a fraction, a negative number — rather than reading the
/// file as some version it never said it was. [kind] names the file for a
/// person: `'scene'`.
@internal
int readFormatVersion(
  Map json,
  String key, {
  required String kind,
  required int missing,
}) {
  final value = json[key];
  if (value == null) return missing;
  if (value is num &&
      value.isFinite &&
      value >= 0 &&
      value == value.roundToDouble()) {
    return value.toInt();
  }
  final shown = value is String ? '"$value"' : '$value';
  throw FormatException(
    'This $kind\'s "$key" is $shown, which is not a format version (a whole '
    'number from 0 up).',
  );
}

/// [read]'s result; a value of the wrong type that it finds — a cast in it
/// failing, as `json['name'] as String?` does on a number — is thrown as a
/// [FormatException] that starts with [what], instead of the [TypeError].
///
/// Readers cast as they go; this is where a broken file stops being a
/// crash and becomes a file that can't be read.
@internal
T readingJson<T>(String what, T Function() read) {
  try {
    return read();
  } on TypeError catch (e) {
    throw FormatException('$what: a value has the wrong type ($e).');
  }
}
