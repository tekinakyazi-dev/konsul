import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kullanıcının sık baktığı bölümler (cihazda saklanır). Güncel sekmesinde en üstte gösterilir.
final favorites = ValueNotifier<Set<String>>({});

Future<void> loadFavorites() async {
  try {
    final l = (await SharedPreferences.getInstance()).getStringList('favorites') ?? const [];
    favorites.value = l.toSet();
  } catch (_) {}
}

Future<void> toggleFavorite(String departmentId) async {
  final s = {...favorites.value};
  if (!s.remove(departmentId)) s.add(departmentId);
  favorites.value = s;
  try {
    await (await SharedPreferences.getInstance()).setStringList('favorites', s.toList());
  } catch (_) {}
}
