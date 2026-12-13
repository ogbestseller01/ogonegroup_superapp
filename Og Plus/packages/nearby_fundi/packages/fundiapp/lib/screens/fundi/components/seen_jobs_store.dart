// lib/screens/fundi/components/seen_jobs_store.dart

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which jobs the fundi already opened (per user).
class SeenJobsStore {
  final String _key;

  SeenJobsStore(int userId) : _key = 'seen_job_ids_$userId';

  Future<Set<int>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_key) ?? const <String>[];
      return saved.map(int.tryParse).whereType<int>().toSet();
    } catch (e) {
      debugPrint('Seen jobs load error: $e');
      return <int>{};
    }
  }

  Future<void> save(Set<int> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, ids.map((e) => e.toString()).toList());
    } catch (e) {
      debugPrint('Seen jobs save error: $e');
    }
  }

  /// Adds one id and persists it (used when a job is opened from elsewhere,
  /// e.g. from the Requests tab).
  Future<void> markSeen(int id) async {
    final ids = await load();
    if (ids.add(id)) await save(ids);
  }
}