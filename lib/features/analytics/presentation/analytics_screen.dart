import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/empty_state_view.dart';

/// Placeholder Analytics screen until expense tracking and charts are wired.
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: const SafeArea(
        child: EmptyStateView(
          icon: Icons.bar_chart_rounded,
          title: 'No insights yet',
          message: 'Monthly spending trends and category breakdowns will appear once you log expenses.',
        ),
      ),
    );
  }
}
