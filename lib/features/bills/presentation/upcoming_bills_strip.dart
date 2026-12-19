import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../expenses/domain/expense_enums.dart';
import '../../expenses/presentation/money_formatter.dart';
import 'bill_form_sheet.dart';
import 'bill_providers.dart';
import 'bills_sheet.dart';

/// Compact horizontal strip of upcoming active bills for the Home screen.
class UpcomingBillsStrip extends ConsumerWidget {
  const UpcomingBillsStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final billsAsync = ref.watch(billsStreamProvider);
    final upcoming = ref.watch(upcomingBillsProvider);
    final hasBills = billsAsync.value?.isNotEmpty ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Upcoming Bills',
                style: textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (hasBills)
              TextButton(
                onPressed: () => BillsSheet.show(context),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Manage'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        billsAsync.when(
          loading: () => _BillsLoadingCard(colorScheme: colorScheme),
          error: (error, _) => _BillsErrorCard(
            onRetry: () => ref.invalidate(billsStreamProvider),
          ),
          data: (_) {
            if (upcoming.isEmpty) {
              return _BillsEmptyCard(
                hasPausedBills: hasBills,
                onAdd: () => BillFormSheet.show(context),
              );
            }

            return SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.zero,
                itemCount: upcoming.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final entry = upcoming[index];
                  return _UpcomingBillCard(
                    entry: entry,
                    onTap: () =>
                        BillFormSheet.show(context, existingBill: entry.bill),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _BillsLoadingCard extends StatelessWidget {
  const _BillsLoadingCard({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Loading bills...',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillsErrorCard extends StatelessWidget {
  const _BillsErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 20, color: colorScheme.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Could not load bills',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _BillsEmptyCard extends StatelessWidget {
  const _BillsEmptyCard({required this.hasPausedBills, required this.onAdd});

  final bool hasPausedBills;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.event_repeat_outlined,
                size: 20,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasPausedBills ? 'No active bills' : 'No bills yet',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasPausedBills
                        ? 'Resume a paused bill from Manage.'
                        : 'Track rent, internet and subscriptions.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Add bill'),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpcomingBillCard extends StatelessWidget {
  const _UpcomingBillCard({required this.entry, required this.onTap});

  static final DateFormat _dueDateFormat = DateFormat('MMM d');

  final UpcomingBill entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final bill = entry.bill;
    final schedule = entry.schedule;
    final isDueToday = schedule.daysRemaining == 0;

    final badgeText = switch (schedule.daysRemaining) {
      0 => 'Due today',
      1 => 'Due tomorrow',
      final days => 'In $days days',
    };
    final badgeBackground = isDueToday
        ? colorScheme.errorContainer
        : colorScheme.primaryContainer;
    final badgeForeground = isDueToday
        ? colorScheme.onErrorContainer
        : colorScheme.onPrimaryContainer;

    return SizedBox(
      width: 172,
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        _iconForCategory(bill.category),
                        size: 16,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBackground,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeText,
                        style: AppTextStyles.tabular(
                          textTheme.labelSmall?.copyWith(
                                color: badgeForeground,
                                fontWeight: FontWeight.w600,
                              ) ??
                              const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  bill.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  MoneyFormatter.format(bill.amountMinor, bill.currency),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ) ??
                        const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Spacer(),
                Text(
                  'Due ${_dueDateFormat.format(schedule.dueDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    textTheme.labelSmall?.copyWith(
                          color: isDueToday
                              ? colorScheme.error
                              : colorScheme.onSurfaceVariant,
                          fontWeight: isDueToday ? FontWeight.w600 : null,
                        ) ??
                        const TextStyle(),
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

IconData _iconForCategory(ExpenseCategory category) => switch (category) {
  ExpenseCategory.food => Icons.restaurant_outlined,
  ExpenseCategory.transport => Icons.directions_car_outlined,
  ExpenseCategory.bills => Icons.receipt_long_outlined,
  ExpenseCategory.shopping => Icons.shopping_bag_outlined,
  ExpenseCategory.health => Icons.favorite_border_rounded,
  ExpenseCategory.other => Icons.category_outlined,
};
