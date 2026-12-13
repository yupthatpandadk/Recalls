import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'settings.dart';

/// Recalls the user has saved. Kept on the phone so they open without internet.
class SavedRecalls extends ChangeNotifier {
  final Settings settings;
  final List<Recall> _items = [];

  SavedRecalls(this.settings) {
    for (final s in settings.savedJson) {
      try {
        _items.add(Recall.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
  }

  List<Recall> get items => List.unmodifiable(_items);
  bool contains(String id) => _items.any((r) => r.id == id);

  Future<void> toggle(Recall r) async {
    if (contains(r.id)) {
      _items.removeWhere((e) => e.id == r.id);
    } else {
      _items.insert(0, r);
    }
    await settings.setSavedJson(_items.map((e) => jsonEncode(e.toJson())).toList());
    notifyListeners();
  }
}
