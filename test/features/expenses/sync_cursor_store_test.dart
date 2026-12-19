import 'package:expense_tracker/features/expenses/data/sync_cursor_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('SharedPreferencesSyncCursorStore persists independent cursors and resets both on user switch', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPreferencesSyncCursorStore();
    final expenseCursor = DateTime.utc(2026, 12, 19, 8, 30);
    final billsCursor = DateTime.utc(2026, 12, 19, 9, 45);

    var cursors = await store.prepareForUser('user-a');
    expect(cursors.lastExpensesPulledAtUtc, isNull);
    expect(cursors.lastBillsPulledAtUtc, isNull);

    await store.saveLastPulledAtUtc(
      userId: 'user-a',
      lastPulledAtUtc: expenseCursor,
    );
    cursors = await store.prepareForUser('user-a');
    expect(cursors.lastExpensesPulledAtUtc, expenseCursor);
    expect(cursors.lastBillsPulledAtUtc, isNull);

    await store.saveBillsCursor(
      userId: 'user-a',
      lastBillsPulledAtUtc: billsCursor,
    );
    cursors = await store.prepareForUser('user-a');
    expect(cursors.lastExpensesPulledAtUtc, expenseCursor);
    expect(cursors.lastBillsPulledAtUtc, billsCursor);

    // Switching users drops both cursors and performs a full pull.
    cursors = await store.prepareForUser('user-b');
    expect(cursors.lastExpensesPulledAtUtc, isNull);
    expect(cursors.lastBillsPulledAtUtc, isNull);

    final secondExpenseCursor = DateTime.utc(2026, 12, 19, 10);
    final secondBillsCursor = DateTime.utc(2026, 12, 19, 11);
    await store.saveLastPulledAtUtc(
      userId: 'user-b',
      lastPulledAtUtc: secondExpenseCursor,
    );
    await store.saveBillsCursor(
      userId: 'user-b',
      lastBillsPulledAtUtc: secondBillsCursor,
    );
    cursors = await store.prepareForUser('user-b');
    expect(cursors.lastExpensesPulledAtUtc, secondExpenseCursor);
    expect(cursors.lastBillsPulledAtUtc, secondBillsCursor);

    await store.clear();
    cursors = await store.prepareForUser('user-b');
    expect(cursors.lastExpensesPulledAtUtc, isNull);
    expect(cursors.lastBillsPulledAtUtc, isNull);
  });

  test('upgraded device keeps existing expense cursor and pulls bills from scratch', () async {
    final existingExpenseCursor = DateTime.utc(2026, 12, 18, 20);
    SharedPreferences.setMockInitialValues({
      'sync.last_synced_user_id': 'user-a',
      'sync.last_pulled_at_utc': existingExpenseCursor.toIso8601String(),
    });
    final store = SharedPreferencesSyncCursorStore();

    final cursors = await store.prepareForUser('user-a');
    expect(cursors.lastExpensesPulledAtUtc, existingExpenseCursor);
    expect(cursors.lastBillsPulledAtUtc, isNull);

    final billsCursor = DateTime.utc(2026, 12, 19, 12);
    await store.saveBillsCursor(
      userId: 'user-a',
      lastBillsPulledAtUtc: billsCursor,
    );
    final updated = await store.prepareForUser('user-a');
    expect(updated.lastExpensesPulledAtUtc, existingExpenseCursor);
    expect(updated.lastBillsPulledAtUtc, billsCursor);
  });

  test('InMemorySyncCursorStore keeps both cursors independent', () async {
    final store = InMemorySyncCursorStore();
    final expenseCursor = DateTime.utc(2026, 12, 19, 8);
    final billsCursor = DateTime.utc(2026, 12, 19, 9);

    await store.saveLastPulledAtUtc(
      userId: 'user-a',
      lastPulledAtUtc: expenseCursor,
    );
    var cursors = await store.prepareForUser('user-a');
    expect(cursors.lastExpensesPulledAtUtc, expenseCursor);
    expect(cursors.lastBillsPulledAtUtc, isNull);

    await store.saveBillsCursor(
      userId: 'user-a',
      lastBillsPulledAtUtc: billsCursor,
    );
    cursors = await store.prepareForUser('user-a');
    expect(cursors.lastExpensesPulledAtUtc, expenseCursor);
    expect(cursors.lastBillsPulledAtUtc, billsCursor);

    cursors = await store.prepareForUser('user-b');
    expect(cursors.lastExpensesPulledAtUtc, isNull);
    expect(cursors.lastBillsPulledAtUtc, isNull);
    expect(store.userId, 'user-b');
    expect(store.lastPulledAtUtc, isNull);
    expect(store.lastBillsPulledAtUtc, isNull);

    await store.saveLastPulledAtUtc(
      userId: 'user-b',
      lastPulledAtUtc: expenseCursor,
    );
    await store.saveBillsCursor(
      userId: 'user-b',
      lastBillsPulledAtUtc: billsCursor,
    );
    await store.clear();
    expect(store.userId, isNull);
    expect(store.lastPulledAtUtc, isNull);
    expect(store.lastBillsPulledAtUtc, isNull);
  });
}
