import 'package:expense_tracker/features/expenses/data/sync_cursor_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'SharedPreferencesSyncCursorStore persists, resets on user switch, clears',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = SharedPreferencesSyncCursorStore();
      final firstCursor = DateTime.utc(2026, 12, 19, 8, 30);

      expect(await store.prepareForUser('user-a'), isNull);

      await store.saveLastPulledAtUtc(
        userId: 'user-a',
        lastPulledAtUtc: firstCursor,
      );
      expect(await store.prepareForUser('user-a'), firstCursor);

      // Switching users drops the previous cursor and performs a full pull.
      expect(await store.prepareForUser('user-b'), isNull);

      final secondCursor = DateTime.utc(2026, 12, 19, 9);
      await store.saveLastPulledAtUtc(
        userId: 'user-b',
        lastPulledAtUtc: secondCursor,
      );
      expect(await store.prepareForUser('user-b'), secondCursor);

      await store.clear();
      expect(await store.prepareForUser('user-b'), isNull);
    },
  );
}
