import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_text_styles.dart';
import '../data/receipt_storage_service.dart';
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

  late final ReceiptStorage _receiptStorage;
  late final String? _originalReceiptPath;

  late CurrencyCode _currency;
  late ExpenseCategory _category;
  late DateTime _expenseDate;

  String? _receiptLocalPath;
  DateTime? _warrantyExpiresAt;

  /// Newly picked receipt files not yet persisted by a successful save.
  final Set<String> _draftReceiptPaths = <String>{};

  QuickAddParseResult? _parsePreview;
  String? _validationError;
  String? _receiptError;

  bool _isSaving = false;
  bool _isPickingReceipt = false;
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

    _receiptStorage = ref.read(receiptStorageProvider);
    _originalReceiptPath = existing?.receiptLocalPath;
    _receiptLocalPath = existing?.receiptLocalPath;
    _warrantyExpiresAt = existing?.warrantyExpiresAt;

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
    if (_draftReceiptPaths.isNotEmpty) {
      final draftPaths = List<String>.of(_draftReceiptPaths);
      _draftReceiptPaths.clear();
      for (final path in draftPaths) {
        unawaited(_receiptStorage.deleteStoredReceipt(path));
      }
    }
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

  Future<void> _pickWarrantyDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(2000);
    final lastDate = DateTime(now.year + 10, 12, 31);
    final rawInitial =
        _warrantyExpiresAt?.toLocal() ??
        DateTime(now.year + 1, now.month, now.day);
    final initialDate = rawInitial.isBefore(firstDate)
        ? firstDate
        : (rawInitial.isAfter(lastDate) ? lastDate : rawInitial);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Warranty / return expiry',
    );
    if (picked != null && mounted) {
      setState(() {
        _warrantyExpiresAt = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _pickReceipt(ReceiptSource source) async {
    if (_isPickingReceipt || _isSaving) {
      return;
    }

    setState(() {
      _isPickingReceipt = true;
      _receiptError = null;
    });

    final result = await _receiptStorage.pickAndStore(source);

    if (!mounted) {
      if (result is ReceiptStored) {
        unawaited(_receiptStorage.deleteStoredReceipt(result.path));
      }
      return;
    }

    switch (result) {
      case ReceiptStored(:final path):
        final previous = _receiptLocalPath;
        if (previous != null &&
            previous != _originalReceiptPath &&
            previous != path) {
          _draftReceiptPaths.remove(previous);
          unawaited(_receiptStorage.deleteStoredReceipt(previous));
        }
        setState(() {
          _receiptLocalPath = path;
          _draftReceiptPaths.add(path);
          _isPickingReceipt = false;
        });
      case ReceiptCancelled():
        setState(() {
          _isPickingReceipt = false;
        });
      case ReceiptFailure(:final message):
        setState(() {
          _isPickingReceipt = false;
          _receiptError = message;
        });
    }
  }

  Future<void> _removeReceipt() async {
    if (_isPickingReceipt || _isSaving) {
      return;
    }

    final previous = _receiptLocalPath;
    setState(() {
      _receiptLocalPath = null;
      _receiptError = null;
    });

    // Only unsaved drafts are removed immediately; an existing saved receipt
    // is deleted after a successful save so cancelling edits never loses it.
    if (previous != null && previous != _originalReceiptPath) {
      _draftReceiptPaths.remove(previous);
      await _receiptStorage.deleteStoredReceipt(previous);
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
            receiptLocalPath: _receiptLocalPath,
            warrantyExpiresAt: _warrantyExpiresAt,
          )
        : await controller.addExpense(
            title: title,
            amountMinor: amountResult.amountMinor!,
            currency: _currency,
            category: _category,
            expenseDate: _expenseDate,
            receiptLocalPath: _receiptLocalPath,
            warrantyExpiresAt: _warrantyExpiresAt,
          );

    if (success) {
      final savedReceiptPath = _receiptLocalPath;
      _draftReceiptPaths.remove(savedReceiptPath);
      final originalReceiptPath = _originalReceiptPath;
      if (originalReceiptPath != null &&
          originalReceiptPath != savedReceiptPath) {
        await _receiptStorage.deleteStoredReceipt(originalReceiptPath);
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      return;
    }

    if (!mounted) {
      return;
    }
    final error = ref.read(expensesControllerProvider).error;
    setState(() {
      _isSaving = false;
      _validationError = error != null
          ? 'Could not save expense: $error'
          : 'Could not save expense. Please try again.';
    });
  }

  Future<void> _delete() async {
    final existing = widget.existingExpense;
    if (existing == null || _isSaving || _isPickingReceipt) {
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
                          onPressed: _isSaving || _isPickingReceipt
                              ? null
                              : _delete,
                          icon: Icon(
                            Icons.delete_outline,
                            color: colorScheme.error,
                          ),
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
                        hintText:
                            'e.g. chai 250 food or uber 12.50 usd transport',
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
                  const SizedBox(height: 16),
                  _ReceiptWarrantySection(
                    receiptLocalPath: _receiptLocalPath,
                    warrantyExpiresAt: _warrantyExpiresAt,
                    isPicking: _isPickingReceipt,
                    receiptError: _receiptError,
                    enabled: !_isSaving && !_isPickingReceipt,
                    onPickCamera: () => _pickReceipt(ReceiptSource.camera),
                    onPickGallery: () => _pickReceipt(ReceiptSource.gallery),
                    onRemoveReceipt: _removeReceipt,
                    onPickWarranty: _pickWarrantyDate,
                    onClearWarranty: () {
                      setState(() {
                        _warrantyExpiresAt = null;
                      });
                    },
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _isSaving || _isPickingReceipt ? null : _save,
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

class _ReceiptWarrantySection extends StatelessWidget {
  const _ReceiptWarrantySection({
    required this.receiptLocalPath,
    required this.warrantyExpiresAt,
    required this.isPicking,
    required this.receiptError,
    required this.enabled,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onRemoveReceipt,
    required this.onPickWarranty,
    required this.onClearWarranty,
  });

  static final DateFormat _warrantyDateFormat = DateFormat('MMM d, yyyy');

  final String? receiptLocalPath;
  final DateTime? warrantyExpiresAt;
  final bool isPicking;
  final String? receiptError;
  final bool enabled;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onRemoveReceipt;
  final VoidCallback onPickWarranty;
  final VoidCallback onClearWarranty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Receipt & warranty',
                  style: textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (receiptLocalPath != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 140,
                width: double.infinity,
                child: Image.file(
                  File(receiptLocalPath!),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: colorScheme.surfaceContainerHigh,
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.broken_image_outlined,
                      size: 28,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Receipt attached',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: enabled ? onRemoveReceipt : null,
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Remove'),
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.error,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: enabled ? onPickCamera : null,
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: const Text('Camera'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: enabled ? onPickGallery : null,
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Gallery'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          if (isPicking) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  'Compressing receipt...',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
          if (receiptError != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, size: 16, color: colorScheme.error),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    receiptError!,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  warrantyExpiresAt == null
                      ? 'Warranty / return date'
                      : 'Warranty until ${_warrantyDateFormat.format(warrantyExpiresAt!.toLocal())}',
                  style: AppTextStyles.tabular(
                    textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface,
                        ) ??
                        const TextStyle(),
                  ),
                ),
              ),
              if (warrantyExpiresAt != null)
                IconButton(
                  tooltip: 'Clear warranty date',
                  onPressed: enabled ? onClearWarranty : null,
                  icon: const Icon(Icons.close, size: 18),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                ),
              TextButton(
                onPressed: enabled ? onPickWarranty : null,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(warrantyExpiresAt == null ? 'Set date' : 'Change'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
