/// Left and right in bone names: a bone's twin across the body, read from
/// how tools name them.
library;

/// Reads which side of the body a bone's name puts it on, and the name its
/// twin on the other side has — for clips played mirrored, in 3-D and 2-D.
///
/// Known: Blender's `hand.L` / `hand_l` / `hand L` (and `-L`), Mixamo's and
/// Unreal's `LeftHand` / `hand_left` / `LEFT_HAND`, VRoid's `J_Bip_L_Hand`
/// and prefixes like `L_hand` / `l.hand`.
abstract final class MirrorNames {
  static const Map<String, String> _swap = {
    'Left': 'Right',
    'Right': 'Left',
    'left': 'right',
    'right': 'left',
    'LEFT': 'RIGHT',
    'RIGHT': 'LEFT',
    'L': 'R',
    'R': 'L',
    'l': 'r',
    'r': 'l',
  };

  /// The name [name]'s twin has on the body's other side, or null when
  /// [name] names no side (a spine, a head).
  static String? otherSide(String name) {
    final words = RegExp('Left|Right|left|right|LEFT|RIGHT');
    final infixes = RegExp('([._\\- ])([LlRr])([._\\- ])');
    final suffixes = RegExp('([._\\- ])([LlRr])\$');
    final prefixes = RegExp('^([LlRr])([._\\- ])');
    final word = words.firstMatch(name);
    if (word != null) {
      return name.replaceRange(word.start, word.end, _swap[word[0]]!);
    }
    final infix = infixes.firstMatch(name);
    if (infix != null) {
      return name.replaceRange(
        infix.start,
        infix.end,
        '${infix[1]}${_swap[infix[2]]}${infix[3]}',
      );
    }
    final suffix = suffixes.firstMatch(name);
    if (suffix != null) {
      return name.replaceRange(
        suffix.start,
        suffix.end,
        '${suffix[1]}${_swap[suffix[2]]}',
      );
    }
    final prefix = prefixes.firstMatch(name);
    if (prefix != null) {
      return name.replaceRange(
        prefix.start,
        prefix.end,
        '${_swap[prefix[1]]}${prefix[2]}',
      );
    }
    return null;
  }

  /// Each of [names]' twin across the body, by index: the [explicit] one
  /// first (either way round), else the one [otherSide] names when it is
  /// in [names], else itself.
  static List<int> pairs(
    List<String?> names, {
    Map<String, String> explicit = const {},
  }) {
    final index = <String, int>{};
    for (var i = 0; i < names.length; i++) {
      final n = names[i];
      if (n != null) index.putIfAbsent(n, () => i);
    }
    final twins = <String, String>{
      for (final e in explicit.entries) ...{e.key: e.value, e.value: e.key},
    };
    return [
      for (var i = 0; i < names.length; i++)
        switch (names[i]) {
          null => i,
          final n =>
            index[twins[n]] ??
                switch (otherSide(n)) {
                  final other? => index[other] ?? i,
                  null => i,
                },
        },
    ];
  }
}
