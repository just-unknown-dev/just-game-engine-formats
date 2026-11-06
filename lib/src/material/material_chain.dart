/// Resolving material variants: a file that names a parent, which may name
/// its own.
library;

import 'material_2d_file.dart';
import 'material_3d_file.dart';

/// A material file with every parent laid under it, and what went wrong on
/// the way.
final class ResolvedMaterial<T> {
  /// The resolved [value], the [chain] of files it was made from and the
  /// [problems] met on the way.
  const ResolvedMaterial(this.value, this.chain, this.problems);

  /// What to draw with: no parent any more.
  final T value;

  /// The files it was made from, the asked-for one first, then its parent,
  /// and so on.
  final List<String> chain;

  /// What went wrong — a parent missing or unreadable, a loop — for a
  /// person. When not empty, [value] is as far as resolving got.
  final List<String> problems;
}

/// Walks a variant's parents and lays each file over the one before.
abstract final class MaterialChain {
  /// The most parents followed: a chain with more is cut there, and says
  /// so.
  static const int maxDepth = 16;

  /// [path]'s material with its parents resolved. [read] gives a file by
  /// path, or null when it is missing or unreadable.
  static ResolvedMaterial<Material3DFile> resolve3D(
    String path,
    Material3DFile? Function(String path) read,
  ) => _resolve<Material3DFile>(
    path,
    read,
    parentOf: (f) => f.parent,
    merge: (child, parent) => child.resolve(parent),
    unparented: (f) => f.copyWith(parent: '', overrides: const {}),
  );

  /// [path]'s 2-D material with its parents resolved.
  static ResolvedMaterial<Material2DFile> resolve2D(
    String path,
    Material2DFile? Function(String path) read,
  ) => _resolve<Material2DFile>(
    path,
    read,
    parentOf: (f) => f.parent,
    merge: (child, parent) => child.resolve(parent),
    unparented: (f) => f.resolve(Material2DFile(kind: f.kind)),
  );

  static ResolvedMaterial<T> _resolve<T>(
    String path,
    T? Function(String path) read, {
    required String Function(T) parentOf,
    required T Function(T child, T parent) merge,
    required T Function(T) unparented,
  }) {
    final chain = <String>[];
    final files = <T>[];
    final problems = <String>[];
    var at = path;
    while (true) {
      if (chain.contains(at)) {
        problems.add('Its parents loop: ${[...chain, at].join(' → ')}.');
        break;
      }
      // The asked-for file and [maxDepth] parents are read; one more is
      // too many.
      if (chain.length > maxDepth) {
        problems.add('It has more than $maxDepth parents.');
        break;
      }
      final file = read(at);
      if (file == null) {
        problems.add(
          chain.isEmpty
              ? '"$at" is missing or unreadable.'
              : 'Its parent "$at" is missing or unreadable.',
        );
        break;
      }
      chain.add(at);
      files.add(file);
      final parent = parentOf(file);
      if (parent.isEmpty) break;
      at = parent;
    }
    if (files.isEmpty) {
      throw StateError('"$path" could not be read: ${problems.join(' ')}');
    }
    // The root drawn first; a root that is itself a variant (its parent was
    // missing or looped) stands on the defaults.
    var value = files.last;
    if (parentOf(value).isNotEmpty) value = unparented(value);
    for (final file in files.reversed.skip(1)) {
      value = merge(file, value);
    }
    return ResolvedMaterial(value, chain, problems);
  }
}
