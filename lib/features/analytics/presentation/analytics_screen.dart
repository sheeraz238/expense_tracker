import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_error_mapper.dart';
import '../../../core/theme/app_chart_palette.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../expenses/domain/expense_enums.dart';
import '../../expenses/presentation/expense_providers.dart';
import '../../expenses/presentation/money_formatter.dart';
import '../domain/analytics_calculator.dart';
import 'analytics_providers.dart';
import 'category_donut_chart.dart';

/// Monthly analytics with category breakdown for the active base currency.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  static final DateFormat _monthFormat = DateFormat('MMMM yyyy');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: SafeArea(
        child: expensesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => EmptyStateView(
            icon: Icons.error_outline,
            title: 'Could not load analytics',
            message: AppErrorMapper.userMessage(error),
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(expensesStreamProvider),
          ),
          data: (_) => const _AnalyticsContent(),
        ),
      ),
    );
  }
}

class _AnalyticsContent extends ConsumerWidget {
  const _AnalyticsContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final month = ref.watch(analyticsMonthProvider);
    final canGoNext = ref.watch(analyticsCanGoNextMonthProvider);
    final summary = ref.watch(analyticsSummaryProvider);
    final palette = AppChartPalette.forBrightness(theme.brightness);

    final monthLabel = AnalyticsScreen._monthFormat.format(month);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('analytics-prev-month'),
                    tooltip: 'Previous month',
                    onPressed: () => ref
                        .read(analyticsMonthProvider.notifier)
                        .previousMonth(),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      monthLabel,
                      key: const ValueKey('analytics-month-label'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.tabular(
                        textTheme.titleMedium?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ) ??
                            const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('analytics-next-month'),
                    tooltip: 'Next month',
                    onPressed: canGoNext
                        ? () => ref
                              .read(analyticsMonthProvider.notifier)
                              .nextMonth()
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!summary.hasExpenses)
            SizedBox(
              height: 360,
              child: EmptyStateView(
                icon: Icons.bar_chart_rounded,
                title: 'No spending this month',
                message:
                    'No expenses logged in $monthLabel yet. '
                    'Add one from Home to see the breakdown.',
              ),
            )
          else ...[
            _TotalSpentCard(summary: summary),
            if (summary.skippedUnconvertedCount > 0) ...[
              const SizedBox(height: 12),
              _UnconvertedNotice(summary: summary),
            ],
            if (summary.categories.isNotEmpty) ...[
              const SizedBox(height: 12),
              _CategoryBreakdownCard(
                summary: summary,
                palette: palette,
                colorScheme: colorScheme,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TotalSpentCard extends StatelessWidget {
  const _TotalSpentCard({required this.summary});

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final countLabel = summary.expenseCount == 1 ? 'expense' : 'expenses';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total spent • ${summary.currency.code}',
              style: textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              MoneyFormatter.format(summary.totalSpentMinor, summary.currency),
              key: const ValueKey('analytics-total-spent'),
              style: AppTextStyles.currencyAmount(
                textTheme,
                base: textTheme.displaySmall?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${summary.expenseCount} $countLabel this month',
              key: const ValueKey('analytics-expense-count'),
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
    );
  }
}

class _UnconvertedNotice extends StatelessWidget {
  const _UnconvertedNotice({required this.summary});

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final count = summary.skippedUnconvertedCount;
    final label = count == 1 ? 'expense' : 'expenses';
    final message = summary.totalSpentMinor == 0
        ? '$count $label in this month could not be converted because '
              'exchange rates are unavailable. Showing ${summary.currency.code} '
              'only — no mixed-currency total was added.'
        : '$count $label could not be converted due to missing exchange '
              'rates and are excluded from totals. Showing '
              '${summary.currency.code} only.';

    return Container(
      key: const ValueKey('analytics-unconverted-notice'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBreakdownCard extends StatelessWidget {
  const _CategoryBreakdownCard({
    required this.summary,
    required this.palette,
    required this.colorScheme,
  });

  final AnalyticsSummary summary;
  final List<Color> palette;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final slices = summary.categories;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Category breakdown',
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: CategoryDonutChart(
                slices: slices,
                colors: palette,
                trackColor: AppChartPalette.track(colorScheme),
              ),
            ),
            const SizedBox(height: 20),
            for (var index = 0; index < slices.length; index++) ...[
              if (index > 0) const SizedBox(height: 14),
              _CategoryRow(
                slice: slices[index],
                currency: summary.currency,
                color: palette[index % palette.length],
                colorScheme: colorScheme,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.slice,
    required this.currency,
    required this.color,
    required this.colorScheme,
  });

  final CategorySpending slice;
  final CurrencyCode currency;
  final Color color;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final shareFraction = (slice.percentage / 100).clamp(0.0, 1.0);

    return Column(
      key: ValueKey('analytics-category-${slice.category.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                slice.category.label,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              MoneyFormatter.format(slice.amountMinor, currency),
              style: AppTextStyles.tabular(
                textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ) ??
                    const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 40,
              child: Text(
                '${slice.percentage}%',
                textAlign: TextAlign.end,
                style: AppTextStyles.tabular(
                  textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ) ??
                      const TextStyle(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 6,
            child: Stack(
              children: [
                Container(color: colorScheme.surfaceContainerHigh),
                FractionallySizedBox(
                  widthFactor: shareFraction,
                  child: Container(color: color),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
