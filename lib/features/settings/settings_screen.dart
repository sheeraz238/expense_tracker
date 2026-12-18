import 'package:material_ui/material_ui.dart';

import '../../core/widgets/empty_state_view.dart';

/// Placeholder Settings screen for currency, budget, lock, and sync controls.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: const SafeArea(
        child: EmptyStateView(
          icon: Icons.settings_outlined,
          title: 'Preferences coming soon',
          message: 'Base currency, monthly budget, app lock, and cloud sync options will live here.',
        ),
      ),
    );
  }
}
