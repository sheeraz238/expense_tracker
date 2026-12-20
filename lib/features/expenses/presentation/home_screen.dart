import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_error_mapper.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/sync_badge.dart';
import '../../bills/presentation/upcoming_bills_strip.dart';
import '../../currency/domain/exchange_rates_snapshot.dart';
import '../../currency/presentation/currency_providers.dart';
import '../domain/expense.dart';
import '../domain/safe_to_spend_calculator.dart';
import 'expense_providers.dart';
import 'expense_tile.dart';
import 'money_formatter.dart';
import 'quick_add_sheet.dart';
import 'sync_providers.dart';

/// Home screen displaying Safe-to-Spend summary, sync badge, and expenses CRUD.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesStreamProvider);
    final syncState = ref.watch(syncStateProvider);
    final unsyncedCount = ref.watch(unsyncedSyncCountProvider).value ?? 0;
    final ratesAsync = ref.watch(exchangeRatesProvider);
    final baseCurrency = ref.watch(baseCurrencyProvider);
    final isCurrencyApiConfigured = ref.watch(currencyApiConfiguredProvider);
    final safeToSpend = ref.watch(safeToSpendProvider);
    final (syncLabel, syncIcon) = _syncBadgeVisual(syncState, unsyncedCount);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PocketLedger'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: SyncBadge(
                label: syncLabel,
                icon: syncIcon,
                isBusy: syncState == SyncState.syncing,
                onTap: () => unawaited(
                  ref.read(syncControllerProvider.notifier).syncNow(),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => QuickAddSheet.show(context),
        tooltip: 'Quick add expense',
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SafeToSpendCard(
                      summary: safeToSpend,
                      ratesAsync: ratesAsync,
                      isExpensesLoading: expensesAsync.isLoading,
                      isCurrencyApiConfigured: isCurrencyApiConfigured,
                    ),
                    const SizedBox(height: 12),
                    const UpcomingBillsStrip(),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            ...expensesAsync.when<List<Widget>>(
              loading: () => const <Widget>[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (error, _) => <Widget>[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyStateView(
                    icon: Icons.error_outline,
                    title: 'Could not load expenses',
                    message: AppErrorMapper.userMessage(error),
                    actionLabel: 'Retry',
                    onAction: () => ref.invalidate(expensesStreamProvider),
                  ),
                ),
              ],
              data: (expenses) {
                if (expenses.isEmpty) {
                  return <Widget>[
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyStateView(
                        icon: Icons.receipt_long_outlined,
                        title: 'No expenses yet',
                        message: 'Tap + to quick-add your first expense in seconds, even offline.',
                        actionLabel: 'Add expense',
                        onAction: () => QuickAddSheet.show(context),
                      ),
                    ),
                  ];
                }

                return <Widget>[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                    sliver: SliverList.builder(
                      itemCount: expenses.length,
                      itemBuilder: (context, index) {
                        final expense = expenses[index];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index == expenses.length - 1 ? 0 : 10,
                          ),
                          child: ExpenseTile(
                            expense: expense,
                            baseCurrency: baseCurrency,
                            exchangeRates: ratesAsync.value,
                            onTap: () => QuickAddSheet.show(
                              context,
                              existingExpense: expense,
                            ),
                            onDelete: () =>
                                _deleteExpense(context, ref, expense),
                          ),
                        );
                      },
                    ),
                  ),
                ];
              },
            ),
          ],
        ),
      ),
    );
  }

  static (String, IconData) _syncBadgeVisual(SyncState state, int count) {
    return switch (state) {
      SyncState.localOnly => ('Local only', Icons.cloud_off_outlined),
      SyncState.idleSynced => ('Synced', Icons.cloud_done_outlined),
      SyncState.pending => ('$count Pending', Icons.cloud_queue_outlined),
      SyncState.syncing => ('Syncing...', Icons.sync),
      SyncState.offlinePending => (
        count > 0 ? 'Offline • $count Pending' : 'Offline',
        Icons.cloud_off_outlined,
      ),
      SyncState.issue => ('Sync Issue', Icons.sync_problem_outlined),
    };
  }

  Future<void> _deleteExpense(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    final success = await ref
        .read(expensesControllerProvider.notifier)
        .softDeleteExpense(expense.id);

    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Removed "${expense.title}"'
              : 'Could not delete "${expense.title}"',
        ),
      ),
    );
  }
}

class _SafeToSpendCard extends StatelessWidget {
  const _SafeToSpendCard({
    required this.summary,
    required this.ratesAsync,
    required this.isExpensesLoading,
    required this.isCurrencyApiConfigured,
  });

  final SafeToSpendSummary summary;
  final AsyncValue<ExchangeRatesSnapshot> ratesAsync;
  final bool isExpensesLoading;
  final bool isCurrencyApiConfigured;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final hasSnapshot = ratesAsync.hasValue;
    final hasRateError = ratesAsync.hasError;
    final String rateStatusText;
    final IconData rateStatusIcon;
    if (!isCurrencyApiConfigured) {
      rateStatusText = 'Base currency only';
      rateStatusIcon = Icons.public;
    } else if (hasRateError) {
      // Riverpod keeps async failures in a retrying loading state with
      // `hasError` set, so surface the offline status immediately.
      rateStatusText = hasSnapshot
          ? 'Rates offline • cached'
          : 'Rates offline • base currency only';
      rateStatusIcon = Icons.cloud_off_outlined;
    } else if (ratesAsync.isLoading) {
      rateStatusText = 'Checking exchange rates...';
      rateStatusIcon = Icons.sync;
    } else {
      final isFromCache = ratesAsync.value?.isFromCache ?? false;
      rateStatusText = isFromCache ? 'Cached rates' : 'Live rates';
      rateStatusIcon = isFromCache
          ? Icons.cloud_queue_outlined
          : Icons.cloud_done_outlined;
    }

    final dayLabel = summary.remainingDaysInclusive == 1 ? 'day' : 'days';
    final statusLine = summary.isOverBudget
        ? 'Over budget by ${MoneyFormatter.format(summary.remainingMinor.abs(), summary.currency)}'
        : '${MoneyFormatter.format(summary.remainingMinor, summary.currency)} left • ${summary.remainingDaysInclusive} $dayLabel remaining';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Safe to spend today',
              style: textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  rateStatusIcon,
                  size: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    rateStatusText,
                    key: const ValueKey('safe-to-spend-rate-status'),
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isExpensesLoading
                  ? '--.--'
                  : MoneyFormatter.format(
                      summary.dailySafeMinor,
                      summary.currency,
                    ),
              style: AppTextStyles.currencyAmount(
                textTheme,
                base: textTheme.displaySmall?.copyWith(
                  color: summary.isOverBudget
                      ? colorScheme.error
                      : colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              statusLine,
              style: AppTextStyles.tabular(
                textTheme.bodySmall?.copyWith(
                      color: summary.isOverBudget
                          ? colorScheme.error
                          : colorScheme.onSurfaceVariant,
                      fontWeight: summary.isOverBudget ? FontWeight.w600 : null,
                    ) ??
                    const TextStyle(),
              ),
            ),
            if (summary.missingRateCount > 0) ...[
              const SizedBox(height: 4),
              Text(
                '${summary.missingRateCount} expense(s) skipped (missing rate)',
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
