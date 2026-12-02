import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';

/// Displays the live offline-first synchronization state driven by [syncStatusProvider].
class VitaSyncChip extends ConsumerWidget {
  const VitaSyncChip({
    super.key,
    this.onTap,
  });

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncStatusProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();

    final (
      String label,
      IconData icon,
      Color fg,
      Color bg,
    ) = switch (syncState.status) {
      SyncStateStatus.synced => (
          'Synced',
          Icons.cloud_done_outlined,
          semantic?.success ?? colors.primary,
          semantic?.successTint ?? colors.primaryContainer,
        ),
      SyncStateStatus.syncing => (
          'Syncing',
          Icons.sync,
          colors.primary,
          colors.primaryContainer,
        ),
      SyncStateStatus.offline => (
          'Offline - will sync',
          Icons.cloud_off_outlined,
          colors.onSurfaceVariant,
          colors.surface,
        ),
      SyncStateStatus.pending => (
          'Pending ${syncState.pendingCount} ${syncState.pendingCount == 1 ? 'item' : 'items'}',
          Icons.schedule_outlined,
          semantic?.warning ?? colors.primary,
          semantic?.warningTint ?? colors.primaryContainer,
        ),
    };

    return Semantics(
      liveRegion: true,
      button: onTap != null,
      label: 'Sync status: $label',
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
          side: BorderSide(color: colors.outline, width: 1.2),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: 36,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
