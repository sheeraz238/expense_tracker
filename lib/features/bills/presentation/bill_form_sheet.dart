import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../currency/presentation/currency_providers.dart';
import '../../expenses/domain/expense_enums.dart';
import '../../expenses/domain/quick_add_parser.dart';
import '../../expenses/presentation/money_formatter.dart';
import '../domain/recurring_bill.dart';
import 'bill_providers.dart';

/// Modal sheet to create or edit a recurring bill.
class BillFormSheet extends ConsumerStatefulWidget {
  const BillFormSheet({super.key, this.existingBill});

  final RecurringBill? existingBill;

  static Future<void> show(
    BuildContext context, {
    RecurringBill? existingBill,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => BillFormSheet(existingBill: existingBill),
    );
  }

  @override
  ConsumerState<BillFormSheet> createState() => _BillFormSheetState();
}

class _BillFormSheetState extends ConsumerState<BillFormSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;

  late CurrencyCode _currency;
  late ExpenseCategory _category;
  late int _dueDay;
  late bool _isActive;

  bool _isSaving = false;
  String? _validationError;

  bool get _isEditing => widget.existingBill != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBill;
    final defaultCurrency = ref.read(baseCurrencyProvider);

    _titleController = TextEditingController(text: existing?.title ?? '');
    _amountController = TextEditingController(
      text: existing != null
          ? MoneyFormatter.toInputString(existing.amountMinor)
          : '',
    );
    _currency = existing?.currency ?? defaultCurrency;
    _category = existing?.category ?? ExpenseCategory.bills;
    _dueDay = existing?.dueDayOfMonth ?? DateTime.now().day;
    _isActive = existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) {
      return;
    }

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _validationError = 'Enter a name for this bill.';
      });
      return;
    }

    // Integer-only parsing (mirrors QuickAddParser) — never uses doubles.
    final amountResult = QuickAddParser.parseAmountMinor(
      _amountController.text,
    );
    if (amountResult.amountMinor == null) {
      setState(() {
        _validationError = amountResult.error ?? 'Enter a valid amount.';
      });
      return;
    }

    if (_dueDay < 1 || _dueDay > 31) {
      setState(() {
        _validationError = 'Due day must be between 1 and 31.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _validationError = null;
    });

    final controller = ref.read(billsControllerProvider.notifier);
    final existing = widget.existingBill;
    final success = existing != null
        ? await controller.updateBill(
            existing,
            title: title,
            amountMinor: amountResult.amountMinor!,
            currency: _currency,
            category: _category,
            dueDayOfMonth: _dueDay,
            isActive: _isActive,
          )
        : await controller.addBill(
            title: title,
            amountMinor: amountResult.amountMinor!,
            currency: _currency,
            category: _category,
            dueDayOfMonth: _dueDay,
            isActive: _isActive,
          );

    if (!mounted) {
      return;
    }

    if (success) {
      Navigator.of(context).pop();
    } else {
      final error = ref.read(billsControllerProvider).error;
      setState(() {
        _isSaving = false;
        _validationError = error != null
            ? 'Could not save bill: $error'
            : 'Could not save bill. Please try again.';
      });
    }
  }

  Future<void> _delete() async {
    final existing = widget.existingBill;
    if (existing == null || _isSaving) {
      return;
    }

    setState(() {
      _isSaving = true;
      _validationError = null;
    });

    final success = await ref
        .read(billsControllerProvider.notifier)
        .softDeleteBill(existing.id);

    if (!mounted) {
      return;
    }

    if (success) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _isSaving = false;
        _validationError = 'Could not delete bill. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isEditing
                              ? 'Edit Recurring Bill'
                              : 'New Recurring Bill',
                          style: textTheme.titleLarge?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_isEditing)
                        IconButton(
                          tooltip: 'Delete bill',
                          onPressed: _isSaving ? null : _delete,
                          icon: Icon(
                            Icons.delete_outline,
                            color: colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) {
                      setState(() {
                        _validationError = null;
                      });
                    },
                    decoration: InputDecoration(
                      labelText: 'Bill title',
                      hintText: 'e.g. Rent, Internet, Netflix',
                      prefixIcon: const Icon(Icons.receipt_long_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: AppTextStyles.tabular(
                      textTheme.titleMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ) ??
                          const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onChanged: (_) {
                      setState(() {
                        _validationError = null;
                      });
                    },
                    decoration: InputDecoration(
                      labelText: 'Amount',
                      prefixText: _currency.symbol,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Currency',
                    style: textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final code in CurrencyCode.values)
                        ChoiceChip(
                          label: Text(code.code),
                          selected: _currency == code,
                          onSelected: (_) {
                            setState(() {
                              _currency = code;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Category',
                    style: textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final category in ExpenseCategory.values)
                        ChoiceChip(
                          label: Text(category.label),
                          selected: _category == category,
                          onSelected: (_) {
                            setState(() {
                              _category = category;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: _dueDay,
                    decoration: InputDecoration(
                      labelText: 'Due day of month',
                      helperText:
                          'Shorter months safely clamp to their last day.',
                      prefixIcon: const Icon(Icons.calendar_month_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: [
                      for (var day = 1; day <= 31; day++)
                        DropdownMenuItem<int>(
                          value: day,
                          child: Text(
                            'Day $day',
                            style: AppTextStyles.tabular(
                              textTheme.bodyMedium ?? const TextStyle(),
                            ),
                          ),
                        ),
                    ],
                    onChanged: _isSaving
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() {
                                _dueDay = value;
                              });
                            }
                          },
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Active',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      _isActive
                          ? 'Shown in Upcoming Bills on Home.'
                          : 'Paused and hidden from Upcoming Bills.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    value: _isActive,
                    onChanged: _isSaving
                        ? null
                        : (value) {
                            setState(() {
                              _isActive = value;
                            });
                          },
                  ),
                  if (_validationError != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 18,
                            color: colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _validationError!,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_isEditing ? 'Save Changes' : 'Add Bill'),
          ),
        ],
      ),
    );
  }
}
