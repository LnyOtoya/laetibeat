import 'dart:collection';

import 'package:material_3_expressive/material_3_expressive.dart';

/// Small LRU cache for artwork-derived [M3EColorScheme]s.
///
/// Playback widgets rebuild frequently (progress, drag, queue state). The
/// scheme inputs are stable per cover + brightness + palette + intensity, so
/// resolving the same MCU palette repeatedly is unnecessary work.
class ArtworkSchemeCache {
  ArtworkSchemeCache._();

  static final ArtworkSchemeCache instance = ArtworkSchemeCache._();

  static const int maxEntries = 24;

  final LinkedHashMap<int, M3EColorScheme> _entries =
      LinkedHashMap<int, M3EColorScheme>();

  M3EColorScheme resolve(int key, M3EColorScheme Function() build) {
    final cached = _entries.remove(key);
    if (cached != null) {
      _entries[key] = cached;
      return cached;
    }
    final value = build();
    _entries[key] = value;
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    return value;
  }

  void clear() => _entries.clear();

  int get length => _entries.length;
}
