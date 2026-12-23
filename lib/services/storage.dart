import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/todo_item.dart';

/// Helyi tárolás: offline is működik, a naptár-szinkron csak ráépül.
class TodoStorage {
  static const _key = 'hangteendo.todos.v1';

  Future<List<TodoItem>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    final items = list
        .map((e) => TodoItem.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.when.compareTo(b.when));
    return items;
  }

  Future<void> save(List<TodoItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final sorted = [...items]..sort((a, b) => a.when.compareTo(b.when));
    await prefs.setString(
      _key,
      jsonEncode(sorted.map((e) => e.toJson()).toList()),
    );
  }
}
