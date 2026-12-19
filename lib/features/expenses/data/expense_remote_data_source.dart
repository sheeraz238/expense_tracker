import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/expense.dart';
import 'expense_remote_dto.dart';

/// Remote operations needed by the sync engine for expenses and receipts.
abstract interface class ExpenseRemoteDataSource {
  /// Fetches a single remote expense row, or `null` when it does not exist.
  Future<Expense?> fetchRemoteExpense(String id);

  /// Upserts the full expense row to `public.expenses` for [userId].
  Future<void> upsertExpense(Expense expense, String userId);

  /// Fetches rows updated after [sinceUtc] (or all rows when `null`), including
  /// soft-deleted rows, ordered by `updated_at` ascending.
  Future<List<Expense>> fetchUpdatedSince(DateTime? sinceUtc);

  /// Uploads [localPath] to the private `receipts` bucket and returns the
  /// stored object path (`{userId}/{expenseId}.jpg`).
  Future<String> uploadReceipt({
    required String userId,
    required String expenseId,
    required String localPath,
  });
}

/// Supabase-backed remote data source for `public.expenses` and `receipts`.
class SupabaseExpenseRemoteDataSource implements ExpenseRemoteDataSource {
  SupabaseExpenseRemoteDataSource(this._client);

  static const String _table = 'expenses';
  static const String _receiptBucket = 'receipts';

  final SupabaseClient _client;

  @override
  Future<Expense?> fetchRemoteExpense(String id) async {
    final row = await _client.from(_table).select().eq('id', id).maybeSingle();
    if (row == null) {
      return null;
    }
    return ExpenseRemoteDto.fromRemoteJson(row);
  }

  @override
  Future<void> upsertExpense(Expense expense, String userId) async {
    await _client
        .from(_table)
        .upsert(ExpenseRemoteDto.toRemoteJson(expense, userId));
  }

  @override
  Future<List<Expense>> fetchUpdatedSince(DateTime? sinceUtc) async {
    final base = _client.from(_table).select();
    final filtered = sinceUtc == null
        ? base
        : base.gt('updated_at', sinceUtc.toUtc().toIso8601String());
    final rows = await filtered.order('updated_at', ascending: true);
    return rows.map(ExpenseRemoteDto.fromRemoteJson).toList(growable: false);
  }

  @override
  Future<String> uploadReceipt({
    required String userId,
    required String expenseId,
    required String localPath,
  }) async {
    final objectPath = '$userId/$expenseId.jpg';
    final bytes = await File(localPath).readAsBytes();
    await _client.storage
        .from(_receiptBucket)
        .uploadBinary(
          objectPath,
          bytes,
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );
    return objectPath;
  }
}

/// No-op remote source used when Supabase is not configured.
///
/// The sync engine skips before calling any method on this implementation.
class UnconfiguredExpenseRemoteDataSource implements ExpenseRemoteDataSource {
  const UnconfiguredExpenseRemoteDataSource();

  Never _fail() => throw StateError('Supabase is not configured.');

  @override
  Future<Expense?> fetchRemoteExpense(String id) async => _fail();

  @override
  Future<void> upsertExpense(Expense expense, String userId) async => _fail();

  @override
  Future<List<Expense>> fetchUpdatedSince(DateTime? sinceUtc) async => _fail();

  @override
  Future<String> uploadReceipt({
    required String userId,
    required String expenseId,
    required String localPath,
  }) async => _fail();
}
