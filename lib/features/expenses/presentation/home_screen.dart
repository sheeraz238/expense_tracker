import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/sync_badge.dart';
import '../domain/expense.dart';
import 'expense_providers.dart';
import 'expense_tile.dart';
import 'money_formatter.dart';
import 'quick_add_sheet.dart';

/// Home screen displaying Safe-to-Spend preview, sync badge, and expenses CRUD.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final expensesAsync = ref.watch(expensesStreamProvider);
    final pendingSyncCount = ref.watch(pendingSyncCountProvider).value ?? 0;
    final budget = ref.watch(monthlyBudgetProvider);
    final safeToSpendMinor = ref.watch(safeToSpendPlaceholderMinorProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PocketLedger'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: SyncBadge(
                label: pendingSyncCount > 0
                    ? '$pendingSyncCount pending'
                    : 'Saved offline',
                icon: pendingSyncCount > 0
                    ? Icons.cloud_queue_outlined
                    : Icons.cloud_off_outlined,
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Card(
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
                      const SizedBox(height: 8),
                      Text(
                        MoneyFormatter.format(
                          safeToSpendMinor,
                          budget.currency,
                        ),
                        style: AppTextStyles.currencyAmount(
                          textTheme,
                          base: textTheme.displaySmall?.copyWith(
                            color: safeToSpendMinor < 0
                                ? colorScheme.error
                                : colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Placeholder preview • ${MoneyFormatter.format(budget.limitMinor, budget.currency)} monthly budget',
                        style: AppTextStyles.tabular(
                          textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ) ??
                              const TextStyle(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: expensesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => EmptyStateView(
                    icon: Icons.error_outline,
                    title: 'Could not load expenses',
                    message: error.toString(),
                    actionLabel: 'Retry',
                    onAction: () => ref.invalidate(expensesStreamProvider),
                  ),
                  data: (expenses) {
                    if (expenses.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.receipt_long_outlined,
                        title: 'No expenses yet',
                        message: 'Tap + to quick-add your first expense in seconds, even offline.',
                        actionLabel: 'Add expense',
                        onAction: () => QuickAddSheet.show(context),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: expenses.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final expense = expenses[index];
                        return ExpenseTile(
                          expense: expense,
                          onTap: () => QuickAddSheet.show(
                            context,
                            existingExpense: expense,
                          ),
                          onDelete: () => _deleteExpense(context, ref, expense),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
