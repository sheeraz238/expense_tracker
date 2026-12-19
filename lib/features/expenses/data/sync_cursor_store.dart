import 'package:shared_preferences/shared_preferences.dart';

/// Both delta-sync cursors resolved for one user in a single check.
class SyncCursors {
  const SyncCursors({this.lastExpensesPulledAtUtc, this.lastBillsPulledAtUtc});

  final DateTime? lastExpensesPulledAtUtc;
  final DateTime? lastBillsPulledAtUtc;
}

/// Persists the independent expenses and bills delta-sync cursors and the user
/// they belong to.
abstract interface class SyncCursorStore {
  /// Resolves both cursors for [userId] in one check.
  ///
  /// When the stored user ID differs, both old cursors are cleared immediately
  /// and empty cursors are returned so the new user performs a full pull.
  Future<SyncCursors> prepareForUser(String userId);

  /// Saves the expenses cursor [lastPulledAtUtc] for [userId].
  Future<void> saveLastPulledAtUtc({
    required String userId,
    required DateTime lastPulledAtUtc,
  });

  /// Saves the separate bills cursor [lastBillsPulledAtUtc] for [userId].
  Future<void> saveBillsCursor({
    required String userId,
    required DateTime lastBillsPulledAtUtc,
  });

  /// Clears both cursors and user association (used on sign-out).
  Future<void> clear();
}

/// [SyncCursorStore] backed by `shared_preferences`.
///
/// The existing expenses key is kept unchanged so upgraded devices retain
/// their expenses sync position.
class SharedPreferencesSyncCursorStore implements SyncCursorStore {
  static const String _lastPulledAtKey = 'sync.last_pulled_at_utc';
  static const String _lastBillsPulledAtKey = 'sync.last_bills_pulled_at_utc';
  static const String _lastSyncedUserIdKey = 'sync.last_synced_user_id';

  @override
  Future<SyncCursors> prepareForUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final storedUserId = prefs.getString(_lastSyncedUserIdKey);
    if (storedUserId != userId) {
      await prefs.remove(_lastPulledAtKey);
      await prefs.remove(_lastBillsPulledAtKey);
      await prefs.setString(_lastSyncedUserIdKey, userId);
      return const SyncCursors();
    }
    return SyncCursors(
      lastExpensesPulledAtUtc: _parseUtc(prefs.getString(_lastPulledAtKey)),
      lastBillsPulledAtUtc: _parseUtc(prefs.getString(_lastBillsPulledAtKey)),
    );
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
  Future<void> saveBillsCursor({
    required String userId,
    required DateTime lastBillsPulledAtUtc,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSyncedUserIdKey, userId);
    await prefs.setString(
      _lastBillsPulledAtKey,
      lastBillsPulledAtUtc.toUtc().toIso8601String(),
    );
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastPulledAtKey);
    await prefs.remove(_lastBillsPulledAtKey);
    await prefs.remove(_lastSyncedUserIdKey);
  }

  static DateTime? _parseUtc(String? raw) {
    if (raw == null) {
      return null;
    }
    return DateTime.tryParse(raw)?.toUtc();
  }
}

/// Deterministic in-memory cursor store for tests and offline stubs.
class InMemorySyncCursorStore implements SyncCursorStore {
  String? _userId;
  DateTime? _lastPulledAtUtc;
  DateTime? _lastBillsPulledAtUtc;

  String? get userId => _userId;
  DateTime? get lastPulledAtUtc => _lastPulledAtUtc;
  DateTime? get lastBillsPulledAtUtc => _lastBillsPulledAtUtc;

  @override
  Future<SyncCursors> prepareForUser(String userId) async {
    if (_userId != userId) {
      _userId = userId;
      _lastPulledAtUtc = null;
      _lastBillsPulledAtUtc = null;
      return const SyncCursors();
    }
    return SyncCursors(
      lastExpensesPulledAtUtc: _lastPulledAtUtc,
      lastBillsPulledAtUtc: _lastBillsPulledAtUtc,
    );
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
  Future<void> saveBillsCursor({
    required String userId,
    required DateTime lastBillsPulledAtUtc,
  }) async {
    _userId = userId;
    _lastBillsPulledAtUtc = lastBillsPulledAtUtc.toUtc();
  }

  @override
  Future<void> clear() async {
    _userId = null;
    _lastPulledAtUtc = null;
    _lastBillsPulledAtUtc = null;
  }
}
