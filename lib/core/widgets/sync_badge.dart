import 'package:material_ui/material_ui.dart';

/// Subtle status pill communicating local/sync state without visual clutter.
class SyncBadge extends StatelessWidget {
  const SyncBadge({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.isBusy = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isBusy) ...[
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 14, color: colorScheme.onPrimaryContainer),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    final badge = onTap == null
        ? pill
        : Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onTap,
              child: pill,
            ),
          );

    return Semantics(
      button: onTap != null,
      label: label,
      child: Tooltip(
        message: onTap == null ? label : '$label — tap to sync now',
        child: badge,
      ),
    );
  }
}
