import 'package:shared_preferences/shared_preferences.dart';

/// Persists the delta-sync cursor and the user it belongs to.
abstract interface class SyncCursorStore {
  /// Returns the stored cursor for [userId].
  ///
  /// When the stored user ID differs, the old cursor is cleared immediately
  /// and `null` is returned so the new user performs a full pull.
  Future<DateTime?> prepareForUser(String userId);

  /// Saves [lastPulledAtUtc] for [userId].
  Future<void> saveLastPulledAtUtc({
    required String userId,
    required DateTime lastPulledAtUtc,
  });

  /// Clears the cursor and user association (used on sign-out).
  Future<void> clear();
}

/// [SyncCursorStore] backed by `shared_preferences`.
class SharedPreferencesSyncCursorStore implements SyncCursorStore {
  static const String _lastPulledAtKey = 'sync.last_pulled_at_utc';
  static const String _lastSyncedUserIdKey = 'sync.last_synced_user_id';

  @override
  Future<DateTime?> prepareForUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final storedUserId = prefs.getString(_lastSyncedUserIdKey);
    if (storedUserId != userId) {
      await prefs.remove(_lastPulledAtKey);
      await prefs.setString(_lastSyncedUserIdKey, userId);
      return null;
    }
    final raw = prefs.getString(_lastPulledAtKey);
    if (raw == null) {
      return null;
    }
    return DateTime.tryParse(raw)?.toUtc();
  }

  @override
  Future<void> saveLastPulledAtUtc({
    required String userId,
    required DateTime lastPulledAtUtc,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSyncedUserIdKey, userId);
    await prefs.setString(
      _lastPulledAtKey,
      lastPulledAtUtc.toUtc().toIso8601String(),
    );
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastPulledAtKey);
    await prefs.remove(_lastSyncedUserIdKey);
  }
}

/// Deterministic in-memory cursor store for tests and offline stubs.
class InMemorySyncCursorStore implements SyncCursorStore {
  String? _userId;
  DateTime? _lastPulledAtUtc;

  String? get userId => _userId;
  DateTime? get lastPulledAtUtc => _lastPulledAtUtc;

  @override
  Future<DateTime?> prepareForUser(String userId) async {
    if (_userId != userId) {
      _userId = userId;
      _lastPulledAtUtc = null;
      return null;
    }
    return _lastPulledAtUtc;
  }

  @override
  Future<void> saveLastPulledAtUtc({
    required String userId,
    required DateTime lastPulledAtUtc,
  }) async {
    _userId = userId;
    _lastPulledAtUtc = lastPulledAtUtc.toUtc();
  }

  @override
  Future<void> clear() async {
    _userId = null;
    _lastPulledAtUtc = null;
  }
}
