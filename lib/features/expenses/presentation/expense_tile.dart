import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../currency/domain/currency_converter.dart';
import '../../currency/domain/exchange_rates_snapshot.dart';
import '../domain/expense.dart';
import '../domain/expense_enums.dart';
import 'money_formatter.dart';

/// Displays a single expense item with tap-to-edit and swipe/action soft delete.
class ExpenseTile extends StatelessWidget {
  const ExpenseTile({
    super.key,
    required this.expense,
    required this.onTap,
    required this.onDelete,
    this.baseCurrency,
    this.exchangeRates,
  });

  final Expense expense;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final CurrencyCode? baseCurrency;
  final ExchangeRatesSnapshot? exchangeRates;

  static final DateFormat _dateFormat = DateFormat('MMM d');
  static final DateFormat _warrantyDateFormat = DateFormat('MMM d, yyyy');

  static IconData iconForCategory(ExpenseCategory category) =>
      switch (category) {
        ExpenseCategory.food => Icons.restaurant_outlined,
        ExpenseCategory.transport => Icons.directions_car_outlined,
        ExpenseCategory.bills => Icons.receipt_long_outlined,
        ExpenseCategory.shopping => Icons.shopping_bag_outlined,
        ExpenseCategory.health => Icons.favorite_border_rounded,
        ExpenseCategory.other => Icons.category_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final showConverted =
        baseCurrency != null &&
        expense.currency != baseCurrency &&
        exchangeRates != null;
    final convertedMinor = showConverted
        ? CurrencyConverter.convertMinor(
            amountMinor: expense.amountMinor,
            from: expense.currency,
            to: baseCurrency!,
            rates: exchangeRates,
          )
        : null;

    return Dismissible(
      key: ValueKey('expense-${expense.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(Icons.delete_outline, color: colorScheme.onErrorContainer),
      ),
      onDismissed: (_) => onDelete(),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    iconForCategory(expense.category),
                    size: 22,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        expense.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${expense.category.label} • ${_dateFormat.format(expense.expenseDate)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (expense.receiptLocalPath != null) ...[
                            const SizedBox(width: 6),
                            Tooltip(
                              message: 'Receipt attached',
                              child: Icon(
                                Icons.receipt_long_outlined,
                                size: 14,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                          if (expense.warrantyExpiresAt != null) ...[
                            const SizedBox(width: 4),
                            Tooltip(
                              message:
                                  'Warranty until ${_warrantyDateFormat.format(expense.warrantyExpiresAt!.toLocal())}',
                              child: Icon(
                                Icons.shield_outlined,
                                size: 14,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      MoneyFormatter.format(
                        expense.amountMinor,
                        expense.currency,
                      ),
                      style: AppTextStyles.tabular(
                        textTheme.titleSmall?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ) ??
                            const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (convertedMinor != null)
                      Text(
                        '≈ ${MoneyFormatter.format(convertedMinor, baseCurrency!)}',
                        style: AppTextStyles.tabular(
                          textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                              ) ??
                              const TextStyle(),
                        ),
                      )
                    else
                      Text(
                        expense.syncStatus.label,
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                IconButton(
                  tooltip: 'Delete expense',
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
