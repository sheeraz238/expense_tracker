import 'dart:async';

import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_error_mapper.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../core/database/database_providers.dart';
import '../expenses/domain/expense_enums.dart';
import '../expenses/presentation/money_formatter.dart';
import '../expenses/presentation/sync_providers.dart';
import 'domain/auth_repository.dart';
import 'domain/user_preferences.dart';
import 'presentation/auth_providers.dart';
import 'presentation/user_preferences_providers.dart';

/// Settings screen with Account & Cloud Sync controls.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();

  bool _budgetEdited = false;
  String? _budgetError;
  String? _budgetConfirmation;
  String? _currencyError;
  String? _currencyConfirmation;

  @override
  void initState() {
    super.initState();
    final initial =
        ref.read(userPreferencesProvider).value ?? UserPreferences.defaults;
    _budgetController.text = MoneyFormatter.toInputString(
      initial.monthlyBudgetMinor,
    );
    ref.listenManual<AsyncValue<UserPreferences>>(userPreferencesProvider, (
      previous,
      next,
    ) {
      final preferences = next.value;
      if (preferences == null || _budgetEdited) {
        return;
      }
      final formatted = MoneyFormatter.toInputString(
        preferences.monthlyBudgetMinor,
      );
      if (_budgetController.text != formatted) {
        _budgetController.text = formatted;
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _selectCurrency(CurrencyCode code) async {
    final saved = await ref
        .read(userPreferencesProvider.notifier)
        .setBaseCurrency(code);
    if (!mounted) {
      return;
    }
    final preferences =
        ref.read(userPreferencesProvider).value ?? UserPreferences.defaults;
    setState(() {
      if (saved) {
        _currencyError = null;
        _currencyConfirmation =
            'Base currency set to ${code.code}. Saved budget is kept as '
            '${MoneyFormatter.format(preferences.monthlyBudgetMinor, code)} '
            '(not auto-converted).';
      } else {
        _currencyConfirmation = null;
        _currencyError = 'Could not save base currency. Please try again.';
      }
    });
  }

  Future<void> _saveBudget() async {
    FocusScope.of(context).unfocus();
    final result = await ref
        .read(userPreferencesProvider.notifier)
        .updateMonthlyBudgetFromText(_budgetController.text);
    if (!mounted) {
      return;
    }

    if (result.isSaved) {
      final preferences =
          ref.read(userPreferencesProvider).value ?? UserPreferences.defaults;
      final amountMinor = result.amountMinor!;
      _budgetEdited = false;
      setState(() {
        _budgetError = null;
        _budgetConfirmation =
            'Budget saved: '
            '${MoneyFormatter.format(amountMinor, preferences.baseCurrency)} '
            '(${preferences.baseCurrency.code})';
      });
    } else {
      setState(() {
        _budgetError = result.errorMessage ?? 'Enter a valid monthly budget.';
        _budgetConfirmation = null;
      });
    }
  }

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();
    final success = await ref
        .read(authControllerProvider.notifier)
        .signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (success && mounted) {
      _passwordController.clear();
    }
  }

  Future<void> _signUp() async {
    FocusScope.of(context).unfocus();
    final success = await ref
        .read(authControllerProvider.notifier)
        .signUp(
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (success && mounted) {
      _passwordController.clear();
    }
  }

  Future<void> _signOutWithWarning(int unsyncedCount) async {
    if (unsyncedCount > 0) {
      final plural = unsyncedCount == 1 ? 'change' : 'changes';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Sign out with unsynced changes?'),
            content: Text(
              'You have $unsyncedCount unsynced $plural. They will stay on '
              'this device and remain pending until you sign back in.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Sign Out'),
              ),
            ],
          );
        },
      );
      if (confirmed != true) {
        return;
      }
    }
    await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final configured = ref.watch(isSupabaseConfiguredProvider);
    final authAsync = ref.watch(authUserProvider);
    final authState = ref.watch(authControllerProvider);
    final syncState = ref.watch(syncStateProvider);
    final syncRun = ref.watch(syncControllerProvider);
    final unsyncedCount = ref.watch(unsyncedSyncCountProvider).value ?? 0;
    final preferences =
        ref.watch(userPreferencesProvider).value ?? UserPreferences.defaults;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Budget & Currency',
                style: textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: _buildBudgetCurrencySection(preferences),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Account & Cloud Sync',
                style: textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: _buildAccountSection(
                    configured: configured,
                    authAsync: authAsync,
                    authState: authState,
                    syncState: syncState,
                    syncRun: syncRun,
                    unsyncedCount: unsyncedCount,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBudgetCurrencySection(UserPreferences preferences) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Base currency',
          style: textTheme.labelMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final code in CurrencyCode.values)
              ChoiceChip(
                key: ValueKey('settings-currency-${code.code}'),
                label: Text(code.code),
                selected: preferences.baseCurrency == code,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                side: BorderSide(
                  color: preferences.baseCurrency == code
                      ? colorScheme.primary
                      : colorScheme.outlineVariant,
                ),
                selectedColor: colorScheme.primaryContainer,
                labelStyle: textTheme.labelLarge?.copyWith(
                  color: preferences.baseCurrency == code
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => _selectCurrency(code),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('settings-budget-field'),
          controller: _budgetController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: AppTextStyles.tabular(
            textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ) ??
                const TextStyle(fontWeight: FontWeight.w600),
          ),
          onChanged: (_) {
            _budgetEdited = true;
            if (_budgetError != null || _budgetConfirmation != null) {
              setState(() {
                _budgetError = null;
                _budgetConfirmation = null;
              });
            }
          },
          decoration: InputDecoration(
            labelText: 'Monthly budget (${preferences.baseCurrency.code})',
            prefixText: '${preferences.baseCurrency.symbol} ',
            suffixText: preferences.baseCurrency.code,
            helperText:
                'Changing base currency does not auto-convert this saved '
                'amount.',
            helperMaxLines: 2,
            errorText: _budgetError,
            errorMaxLines: 2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          key: const ValueKey('settings-save-budget'),
          onPressed: _saveBudget,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Save Budget'),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 42),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_budgetConfirmation != null)
                _InlineMessage(message: _budgetConfirmation!, isError: false),
              if (_budgetConfirmation != null &&
                  (_currencyConfirmation != null || _currencyError != null))
                const SizedBox(height: 8),
              if (_currencyConfirmation != null)
                _InlineMessage(message: _currencyConfirmation!, isError: false),
              if (_currencyError != null)
                _InlineMessage(message: _currencyError!, isError: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAccountSection({
    required bool configured,
    required AsyncValue<AuthUser?> authAsync,
    required AuthUiState authState,
    required SyncState syncState,
    required SyncRunState syncRun,
    required int unsyncedCount,
  }) {
    if (!configured) {
      return const _UnconfiguredNotice();
    }

    return authAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => _InlineMessage(
        message:
            'Could not load account state. '
            '${AppErrorMapper.userMessage(error)}',
        isError: true,
      ),
      data: (user) {
        if (user == null) {
          return _buildSignedOutForm(authState);
        }
        return _buildSignedInView(
          email: user.email,
          authState: authState,
          syncState: syncState,
          syncRun: syncRun,
          unsyncedCount: unsyncedCount,
        );
      },
    );
  }

  Widget _buildSignedOutForm(AuthUiState authState) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Sign in to back up expenses and private receipts.',
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('settings-email-field'),
          controller: _emailController,
          enabled: !authState.isLoading,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          onChanged: (_) {
            if (ref.read(authControllerProvider).errorMessage != null) {
              ref.read(authControllerProvider.notifier).clearMessages();
            }
          },
          decoration: InputDecoration(
            labelText: 'Email',
            hintText: 'you@example.com',
            prefixIcon: const Icon(Icons.email_outlined),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('settings-password-field'),
          controller: _passwordController,
          enabled: !authState.isLoading,
          obscureText: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _signIn(),
          onChanged: (_) {
            if (ref.read(authControllerProvider).errorMessage != null) {
              ref.read(authControllerProvider.notifier).clearMessages();
            }
          },
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        if (authState.errorMessage != null) ...[
          const SizedBox(height: 12),
          _InlineMessage(message: authState.errorMessage!, isError: true),
        ],
        if (authState.infoMessage != null) ...[
          const SizedBox(height: 12),
          _InlineMessage(message: authState.infoMessage!, isError: false),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: authState.isLoading ? null : _signIn,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: authState.isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Sign In'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: authState.isLoading ? null : _signUp,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Create Account'),
        ),
        const SizedBox(height: 12),
        Text(
          'Email and password only. Expenses are saved locally first and stay '
          'on this device until you sign in and sync.',
          style: textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildSignedInView({
    required String email,
    required AuthUiState authState,
    required SyncState syncState,
    required SyncRunState syncRun,
    required int unsyncedCount,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final lastSynced = syncRun.lastSyncedAtUtc;
    final isSyncing = syncState == SyncState.syncing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CircleAvatar(
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              child: const Icon(Icons.person_outline),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Signed in as',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email.isEmpty ? 'Account' : email,
                    style: textTheme.bodyLarge?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _InfoRow(
          label: 'Last synced',
          value: lastSynced == null
              ? 'Not synced yet'
              : DateFormat('MMM d, y • h:mm a').format(lastSynced.toLocal()),
          isTabular: lastSynced != null,
        ),
        const SizedBox(height: 8),
        _InfoRow(
          label: 'Status',
          value: _syncStateDescription(syncState, unsyncedCount),
        ),
        if (syncRun.errorMessage != null) ...[
          const SizedBox(height: 12),
          _InlineMessage(message: syncRun.errorMessage!, isError: true),
        ],
        if (authState.errorMessage != null) ...[
          const SizedBox(height: 12),
          _InlineMessage(message: authState.errorMessage!, isError: true),
        ],
        if (authState.infoMessage != null) ...[
          const SizedBox(height: 12),
          _InlineMessage(message: authState.infoMessage!, isError: false),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: isSyncing
              ? null
              : () => unawaited(
                  ref.read(syncControllerProvider.notifier).syncNow(),
                ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: isSyncing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync),
          label: Text(isSyncing ? 'Syncing...' : 'Sync Now'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: authState.isLoading
              ? null
              : () => _signOutWithWarning(unsyncedCount),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Sign Out'),
        ),
      ],
    );
  }

  static String _syncStateDescription(SyncState state, int unsyncedCount) {
    return switch (state) {
      SyncState.localOnly => 'Local only',
      SyncState.idleSynced => 'All changes synced',
      SyncState.pending =>
        '$unsyncedCount pending ${unsyncedCount == 1 ? 'change' : 'changes'}',
      SyncState.syncing => 'Syncing changes...',
      SyncState.offlinePending =>
        unsyncedCount > 0
            ? 'Offline • $unsyncedCount pending ${unsyncedCount == 1 ? 'change' : 'changes'}'
            : 'Offline — changes sync when back online',
      SyncState.issue => 'Sync issue — review the message below',
    };
  }
}

class _UnconfiguredNotice extends StatelessWidget {
  const _UnconfiguredNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.cloud_off_outlined, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cloud sync is not configured',
                style: textTheme.titleSmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Provide SUPABASE_URL and SUPABASE_ANON_KEY through '
                '--dart-define-from-file=.env.json to enable sign-in and '
                'private receipt backup. Everything keeps working offline.',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final background = isError
        ? colorScheme.errorContainer
        : colorScheme.primaryContainer;
    final foreground = isError
        ? colorScheme.onErrorContainer
        : colorScheme.onPrimaryContainer;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            size: 18,
            color: foreground,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodySmall?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.isTabular = false,
  });

  final String label;
  final String value;
  final bool isTabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final valueStyle = textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurface,
      fontWeight: FontWeight.w500,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: isTabular
                ? AppTextStyles.tabular(valueStyle ?? const TextStyle())
                : valueStyle,
          ),
        ),
      ],
    );
  }
}
