import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_text_styles.dart';
import '../domain/expense.dart';
import '../domain/expense_enums.dart';
import '../domain/quick_add_parser.dart';
import 'expense_providers.dart';
import 'money_formatter.dart';

/// Modal bottom sheet for quick-adding or editing an expense.
class QuickAddSheet extends ConsumerStatefulWidget {
  const QuickAddSheet({super.key, this.existingExpense});

  final Expense? existingExpense;

  static Future<void> show(BuildContext context, {Expense? existingExpense}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => QuickAddSheet(existingExpense: existingExpense),
    );
  }

  @override
  ConsumerState<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<QuickAddSheet> {
  static final DateFormat _dateFormat = DateFormat('EEE, MMM d, yyyy');

  late final TextEditingController _smartController;
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;

  late CurrencyCode _currency;
  late ExpenseCategory _category;
  late DateTime _expenseDate;

  QuickAddParseResult? _parsePreview;
  String? _validationError;

  bool _isSaving = false;
  bool _titleOverridden = false;
  bool _amountOverridden = false;
  bool _currencyOverridden = false;
  bool _categoryOverridden = false;

  bool get _isEditing => widget.existingExpense != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingExpense;
    final defaultCurrency = ref.read(monthlyBudgetProvider).currency;

    _smartController = TextEditingController();
    _titleController = TextEditingController(text: existing?.title ?? '');
    _amountController = TextEditingController(
      text: existing != null
          ? MoneyFormatter.toInputString(existing.amountMinor)
          : '',
    );
    _currency = existing?.currency ?? defaultCurrency;
    _category = existing?.category ?? ExpenseCategory.other;
    _expenseDate = existing?.expenseDate ?? DateTime.now();

    if (existing != null) {
      _titleOverridden = true;
      _amountOverridden = true;
      _currencyOverridden = true;
      _categoryOverridden = true;
    }
  }

  @override
  void dispose() {
    _smartController.dispose();
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _onSmartTextChanged(String value) {
    final parser = ref.read(quickAddParserProvider);
    final defaultCurrency = ref.read(monthlyBudgetProvider).currency;
    final trimmed = value.trim();

    if (trimmed.isEmpty) {
      setState(() {
        _parsePreview = null;
        _validationError = null;
      });
      return;
    }

    final parsed = parser.parse(trimmed, baseCurrency: defaultCurrency);
    setState(() {
      _parsePreview = parsed;
      _validationError = null;

      if (!_titleOverridden && parsed.title.isNotEmpty) {
        _titleController.text = parsed.title;
      }
      if (!_amountOverridden && parsed.amountMinor != null) {
        _amountController.text = MoneyFormatter.toInputString(
          parsed.amountMinor!,
        );
      }
      if (!_currencyOverridden) {
        _currency = parsed.currency;
      }
      if (!_categoryOverridden) {
        _category = parsed.category;
      }
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        _expenseDate = picked;
      });
    }
  }

  Future<void> _save() async {
    if (_isSaving) {
      return;
    }

    final amountText = _amountController.text.trim();
    final amountResult = QuickAddParser.parseAmountMinor(amountText);
    if (amountResult.amountMinor == null) {
      setState(() {
        _validationError = amountResult.error ?? 'Enter a valid amount.';
      });
      return;
    }

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _validationError = 'Enter a title for this expense.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _validationError = null;
    });

    final controller = ref.read(expensesControllerProvider.notifier);
    final success = _isEditing
        ? await controller.updateExpense(
            widget.existingExpense!,
            title: title,
            amountMinor: amountResult.amountMinor!,
            currency: _currency,
            category: _category,
            expenseDate: _expenseDate,
          )
        : await controller.addExpense(
            title: title,
            amountMinor: amountResult.amountMinor!,
            currency: _currency,
            category: _category,
            expenseDate: _expenseDate,
          );

    if (!mounted) {
      return;
    }

    if (success) {
      Navigator.of(context).pop();
    } else {
      final error = ref.read(expensesControllerProvider).error;
      setState(() {
        _isSaving = false;
        _validationError = error != null
            ? 'Could not save expense: $error'
            : 'Could not save expense. Please try again.';
      });
    }
  }

  Future<void> _delete() async {
    final existing = widget.existingExpense;
    if (existing == null || _isSaving) {
      return;
    }

    setState(() {
      _isSaving = true;
      _validationError = null;
    });

    final success = await ref
        .read(expensesControllerProvider.notifier)
        .softDeleteExpense(existing.id);

    if (!mounted) {
      return;
    }

    if (success) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _isSaving = false;
        _validationError = 'Could not delete expense. Please try again.';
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isEditing ? 'Edit Expense' : 'Quick Add',
                    style: textTheme.titleLarge?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_isEditing)
                  IconButton(
                    tooltip: 'Delete expense',
                    onPressed: _isSaving ? null : _delete,
                    icon: Icon(Icons.delete_outline, color: colorScheme.error),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (!_isEditing) ...[
              TextField(
                controller: _smartController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onChanged: _onSmartTextChanged,
                decoration: InputDecoration(
                  labelText: 'Smart entry',
                  hintText: 'e.g. chai 250 food or uber 12.50 usd transport',
                  prefixIcon: const Icon(Icons.bolt_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_parsePreview != null) ...[
                const SizedBox(height: 10),
                _ParsePreviewRow(result: _parsePreview!),
              ],
              const SizedBox(height: 16),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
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
                        _amountOverridden = true;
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
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) {
                      setState(() {
                        _titleOverridden = true;
                        _validationError = null;
                      });
                    },
                    decoration: InputDecoration(
                      labelText: 'Title',
                      hintText: 'What did you spend on?',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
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
                        _currencyOverridden = true;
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
                for (final cat in ExpenseCategory.values)
                  ChoiceChip(
                    label: Text(cat.label),
                    selected: _category == cat,
                    onSelected: (_) {
                      setState(() {
                        _category = cat;
                        _categoryOverridden = true;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(_dateFormat.format(_expenseDate)),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            if (_validationError != null) ...[
              const SizedBox(height: 12),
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
            const SizedBox(height: 16),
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
                  : Text(_isEditing ? 'Save Changes' : 'Save Expense'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParsePreviewRow extends StatelessWidget {
  const _ParsePreviewRow({required this.result});

  final QuickAddParseResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    if (!result.isValid) {
      return Text(
        result.errorMessage ?? 'Could not parse amount yet.',
        style: textTheme.bodySmall?.copyWith(color: colorScheme.error),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _PreviewChip(
          label: MoneyFormatter.format(result.amountMinor!, result.currency),
          isNumeric: true,
        ),
        _PreviewChip(label: result.currency.code),
        _PreviewChip(label: result.category.label),
        _PreviewChip(label: result.title),
      ],
    );
  }
}

class _PreviewChip extends StatelessWidget {
  const _PreviewChip({required this.label, this.isNumeric = false});

  final String label;
  final bool isNumeric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final baseStyle =
        theme.textTheme.labelSmall?.copyWith(
          color: colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ) ??
        const TextStyle(fontWeight: FontWeight.w600);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: isNumeric ? AppTextStyles.tabular(baseStyle) : baseStyle,
      ),
    );
  }
}
