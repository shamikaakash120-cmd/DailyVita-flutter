import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/app_providers.dart';
import '../constants/app_constants.dart';
import 'vita_sync_chip.dart';

/// Shared AppBar for DailyVita's 5 primary tabs.
///
/// Renders the page title on the left, and [VitaSyncChip] plus a user-initial
/// profile avatar button on the right.
class DailyVitaAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const DailyVitaAppBar({
    super.key,
    required this.title,
  });

  final String title;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = ref.watch(authStateProvider).value;
    final initial = _extractInitial(user?.displayName, user?.email);

    return AppBar(
      title: Text(title),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Center(
            child: VitaSyncChip(
              onTap: () {
                if (ref.read(currentUserIdProvider) != null) {
                  ref.read(syncServiceProvider).syncNow();
                }
              },
            ),
          ),
        ),
        Semantics(
          button: true,
          label: 'Open profile and settings',
          child: InkWell(
            onTap: () => context.push('/profile'),
            customBorder: const CircleBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppConstants.minTouchTarget,
                minHeight: AppConstants.minTouchTarget,
              ),
              child: Center(
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.primary,
                  child: Text(
                    initial,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  String _extractInitial(String? displayName, String? email) {
    final source = (displayName != null && displayName.trim().isNotEmpty)
        ? displayName.trim()
        : (email != null && email.trim().isNotEmpty ? email.trim() : 'U');
    return source.substring(0, 1).toUpperCase();
  }
}
