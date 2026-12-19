import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/recurring_bill.dart';
import 'bill_remote_dto.dart';

/// Remote operations needed by the sync engine for recurring bills.
abstract interface class BillRemoteDataSource {
  /// Fetches a single remote bill row, or `null` when it does not exist.
  Future<RecurringBill?> fetchRemoteBill(String id);

  /// Upserts the full bill row to `public.recurring_bills` for [userId].
  Future<void> upsertBill(RecurringBill bill, String userId);

  /// Fetches rows updated after [sinceUtc] (or all rows when `null`), including
  /// soft-deleted rows, ordered by `updated_at` ascending.
  Future<List<RecurringBill>> fetchUpdatedSince(DateTime? sinceUtc);
}

/// Supabase-backed remote data source for `public.recurring_bills`.
class SupabaseBillRemoteDataSource implements BillRemoteDataSource {
  SupabaseBillRemoteDataSource(this._client);

  static const String _table = 'recurring_bills';

  final SupabaseClient _client;

  @override
  Future<RecurringBill?> fetchRemoteBill(String id) async {
    final row = await _client.from(_table).select().eq('id', id).maybeSingle();
    if (row == null) {
      return null;
    }
    return BillRemoteDto.fromRemoteJson(row);
  }

  @override
  Future<void> upsertBill(RecurringBill bill, String userId) async {
    await _client.from(_table).upsert(BillRemoteDto.toRemoteJson(bill, userId));
  }

  @override
  Future<List<RecurringBill>> fetchUpdatedSince(DateTime? sinceUtc) async {
    final base = _client.from(_table).select();
    final filtered = sinceUtc == null
        ? base
        : base.gt('updated_at', sinceUtc.toUtc().toIso8601String());
    final rows = await filtered.order('updated_at', ascending: true);
    return rows.map(BillRemoteDto.fromRemoteJson).toList(growable: false);
  }
}

/// No-op remote source used when Supabase is not configured.
///
/// The sync engine skips before calling any method on this implementation.
class UnconfiguredBillRemoteDataSource implements BillRemoteDataSource {
  const UnconfiguredBillRemoteDataSource();

  Never _fail() => throw StateError('Supabase is not configured.');

  @override
  Future<RecurringBill?> fetchRemoteBill(String id) async => _fail();

  @override
  Future<void> upsertBill(RecurringBill bill, String userId) async => _fail();

  @override
  Future<List<RecurringBill>> fetchUpdatedSince(DateTime? sinceUtc) async =>
      _fail();
}
