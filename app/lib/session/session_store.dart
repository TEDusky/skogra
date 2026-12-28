import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'session.dart';

/// Where the session is kept, so a killed app reopens where it was, and the
/// tags used lately, to pick from.
abstract interface class SessionStore {
  Session? load();
  void save(Session s);

  /// The last used first.
  List<String> loadTags();
  void saveTags(List<String> tags);
}

/// Kept only while the app runs: for tests and previews. Keeps what the
/// real store keeps, no more.
class MemorySessionStore implements SessionStore {
  MemorySessionStore([Session? s, List<String> tags = const []])
    : _json = s?.toJson(),
      _tags = List.of(tags);
  Map<String, Object?>? _json;
  List<String> _tags;

  @override
  Session? load() => _json == null ? null : Session.fromJson(_json!);

  @override
  void save(Session s) => _json = s.toJson();

  @override
  List<String> loadTags() => List.of(_tags);

  @override
  void saveTags(List<String> tags) => _tags = List.of(tags);
}

/// Kept in shared preferences: the session as one small JSON string.
class PrefsSessionStore implements SessionStore {
  PrefsSessionStore(this._prefs);
  final SharedPreferences _prefs;

  static const _key = 'session', _tagsKey = 'tags';

  static Future<PrefsSessionStore> open() async =>
      PrefsSessionStore(await SharedPreferences.getInstance());

  @override
  Session? load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return null;
    try {
      return Session.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {
      // Unreadable (an older shape, say): start idle rather than not start.
      return null;
    }
  }

  @override
  void save(Session s) => _prefs.setString(_key, jsonEncode(s.toJson()));

  @override
  List<String> loadTags() => _prefs.getStringList(_tagsKey) ?? [];

  @override
  void saveTags(List<String> tags) => _prefs.setStringList(_tagsKey, tags);
}
