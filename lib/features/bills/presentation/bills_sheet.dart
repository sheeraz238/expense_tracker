import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../expenses/domain/expense_enums.dart';
import '../../expenses/presentation/money_formatter.dart';
import '../domain/bill_schedule_helper.dart';
import '../domain/recurring_bill.dart';
import 'bill_form_sheet.dart';
import 'bill_providers.dart';

/// Modal sheet for managing recurring bills: add, edit, pause/resume, delete.
class BillsSheet extends ConsumerWidget {
  const BillsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const BillsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final billsAsync = ref.watch(billsStreamProvider);
    final now = ref.watch(billClockProvider)();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Recurring Bills',
                    style: textTheme.titleLarge?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => BillFormSheet.show(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add bill'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: billsAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 32,
                        color: colorScheme.error,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Could not load bills',
                        style: textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        error.toString(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                        onPressed: () => ref.invalidate(billsStreamProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                data: (bills) {
                  if (bills.isEmpty) {
                    return _BillsEmptyState(
                      onAdd: () => BillFormSheet.show(context),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 4),
                    itemCount: bills.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final bill = bills[index];
                      return _BillCard(
                        bill: bill,
                        now: now,
                        onTap: () =>
                            BillFormSheet.show(context, existingBill: bill),
                        onToggle: (value) =>
                            _toggleBill(context, ref, bill, value),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleBill(
    BuildContext context,
    WidgetRef ref,
    RecurringBill bill,
    bool isActive,
  ) async {
    final success = await ref
        .read(billsControllerProvider.notifier)
        .setActive(bill, isActive);
    if (!context.mounted || success) {
      return;
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text('Could not update "${bill.title}".')),
    );
  }
}

class _BillsEmptyState extends StatelessWidget {
  const _BillsEmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.event_repeat_outlined,
              size: 28,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No recurring bills yet',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add rent, internet, or subscriptions to see their due-date countdown.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.tonal(onPressed: onAdd, child: const Text('Add bill')),
        ],
      ),
    );
  }
}

class _BillCard extends StatelessWidget {
  const _BillCard({
    required this.bill,
    required this.now,
    required this.onTap,
    required this.onToggle,
  });

  final RecurringBill bill;
  final DateTime now;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final schedule = BillScheduleHelper.scheduleFor(
      dueDayOfMonth: bill.dueDayOfMonth,
      now: now,
    );

    final String subtitle;
    if (!bill.isActive) {
      subtitle = 'Paused • Day ${bill.dueDayOfMonth}';
    } else if (schedule.daysRemaining == 0) {
      subtitle = 'Day ${bill.dueDayOfMonth} • Due today';
    } else {
      subtitle =
          'Day ${bill.dueDayOfMonth} • In ${schedule.daysRemaining} '
          '${schedule.daysRemaining == 1 ? 'day' : 'days'}';
    }

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _iconForCategory(bill.category),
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
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
              const SizedBox(width: 8),
              Text(
                MoneyFormatter.format(bill.amountMinor, bill.currency),
                style: AppTextStyles.tabular(
                  textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ) ??
                      const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 2),
              Switch.adaptive(value: bill.isActive, onChanged: onToggle),
            ],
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
