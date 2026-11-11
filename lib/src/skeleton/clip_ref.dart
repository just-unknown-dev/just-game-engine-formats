/// Clip references: a clip of the entity's own model, or of another model
/// file, by name — and played mirrored.
library;

/// A clip as an animator state, a blend motion, an action or an override set
/// names it.
///
/// - `walk`: the clip called `walk` in the entity's own model.
/// - `assets/anims/locomotion.glb#walk`: the clip `walk` of another model
///   file. The engine binds it to the entity's skeleton by bone name, and
///   retargets it when the two skeletons differ.
/// - `punch~mirror` (or `assets/anims/combat.glb#punch~mirror`): the clip
///   played with left and right swapped.
///
/// Text before a `#` is a source only when it ends in a model file's
/// extension ([modelExtensions]), so a clip whose own name has a `#` in it
/// still reads as a clip.
final class ClipRef {
  /// The clip [clip], of [source] (empty: the entity's own model), mirrored
  /// when [mirrored].
  const ClipRef(this.clip, {this.source = '', this.mirrored = false});

  /// Reads a clip key: `[<source>#]<clip>[~mirror]`.
  factory ClipRef.parse(String key) {
    var rest = key;
    var mirrored = false;
    if (rest.endsWith(mirrorSuffix)) {
      mirrored = true;
      rest = rest.substring(0, rest.length - mirrorSuffix.length);
    }
    for (var i = rest.indexOf('#'); i >= 0; i = rest.indexOf('#', i + 1)) {
      if (isModelPath(rest.substring(0, i))) {
        return ClipRef(
          rest.substring(i + 1),
          source: rest.substring(0, i),
          mirrored: mirrored,
        );
      }
    }
    return ClipRef(rest, mirrored: mirrored);
  }

  /// What ends a mirrored clip's key.
  static const String mirrorSuffix = '~mirror';

  /// The file endings a [source] can have.
  static const List<String> modelExtensions = ['.glb', '.gltf', '.jmodel'];

  /// The clip's name in its model.
  final String clip;

  /// The model file it is in; empty for the entity's own model.
  final String source;

  /// Whether it plays with left and right swapped.
  final bool mirrored;

  /// Whether it is in another model file.
  bool get isExternal => source.isNotEmpty;

  /// This clip, not mirrored: the key the clip itself goes by.
  ClipRef get unmirrored => mirrored ? ClipRef(clip, source: source) : this;

  /// This clip with [mirrored] set to [value].
  ClipRef withMirrored(bool value) =>
      value == mirrored ? this : ClipRef(clip, source: source, mirrored: value);

  /// The key it is written as: what [ClipRef.parse] reads back.
  String get key =>
      '${source.isEmpty ? '' : '$source#'}$clip'
      '${mirrored ? mirrorSuffix : ''}';

  /// Whether [path] names a model file.
  static bool isModelPath(String path) {
    final lower = path.toLowerCase();
    for (final e in modelExtensions) {
      if (lower.length > e.length && lower.endsWith(e)) return true;
    }
    return false;
  }

  /// Whether [key] names a clip in another model file.
  static bool isExternalKey(String key) => ClipRef.parse(key).isExternal;

  /// Whether [key] names a clip played mirrored.
  static bool isMirroredKey(String key) => key.endsWith(mirrorSuffix);

  /// [key] the other way round: mirrored when it was not, as made when it
  /// was.
  static String mirrorKey(String key) => isMirroredKey(key)
      ? key.substring(0, key.length - mirrorSuffix.length)
      : '$key$mirrorSuffix';

  @override
  bool operator ==(Object other) =>
      other is ClipRef &&
      other.clip == clip &&
      other.source == source &&
      other.mirrored == mirrored;

  @override
  int get hashCode => Object.hash(clip, source, mirrored);

  @override
  String toString() => key;
}
