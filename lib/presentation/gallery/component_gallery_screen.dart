import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/validators/form_validators.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_chip.dart';
import '../../core/widgets/vita_empty_state.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../core/widgets/vita_ring.dart';
import '../../core/widgets/vita_streak_card.dart';
import '../../core/widgets/vita_sync_chip.dart';
import '../../core/widgets/vita_text_field.dart';
import '../../data/sync/sync_service.dart';
import '../../providers/app_providers.dart';

/// Temporary gallery screen to preview all DailyVita core widgets in light/dark mode.
class ComponentGalleryScreen extends ConsumerStatefulWidget {
  const ComponentGalleryScreen({super.key});

  @override
  ConsumerState<ComponentGalleryScreen> createState() =>
      _ComponentGalleryScreenState();
}

class _ComponentGalleryScreenState
    extends ConsumerState<ComponentGalleryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _selectedFilter = 'All';
  bool _buttonLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Component Gallery'),
        actions: [
          IconButton(
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () {
              final next = themeMode == ThemeMode.dark
                  ? ThemeMode.light
                  : ThemeMode.dark;
              ref.read(themeModeProvider.notifier).setThemeMode(next);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.pagePadding),
        children: [
          _SectionTitle('VitaRing (0, 35, 72, 100)'),
          VitaCard(
            child: Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: 16,
              runSpacing: 16,
              children: const [
                VitaRing(value: 0, size: 96, strokeWidth: 10, label: 'Start'),
                VitaRing(value: 35, size: 96, strokeWidth: 10, label: 'Low'),
                VitaRing(value: 72, size: 96, strokeWidth: 10, label: 'Good'),
                VitaRing(value: 100, size: 96, strokeWidth: 10, label: 'Peak'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('VitaStreakCard'),
          const VitaStreakCard(currentStreak: 7, bestStreak: 14),
          const SizedBox(height: 16),
          _SectionTitle('VitaSyncChip (Provider-driven)'),
          VitaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const VitaSyncChip(),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    VitaChip(
                      label: 'Synced',
                      selected: ref.watch(syncStateProvider).status ==
                              SyncStatusPhase.idle &&
                          ref.watch(syncStateProvider).pendingCount == 0,
                      onSelected: (_) => ref
                          .read(syncStateProvider.notifier)
                          .update(const SyncState(status: SyncStatusPhase.idle)),
                    ),
                    VitaChip(
                      label: 'Syncing',
                      selected: ref.watch(syncStateProvider).status ==
                          SyncStatusPhase.syncing,
                      onSelected: (_) => ref
                          .read(syncStateProvider.notifier)
                          .update(
                            const SyncState(status: SyncStatusPhase.syncing),
                          ),
                    ),
                    VitaChip(
                      label: 'Offline',
                      selected: ref.watch(syncStateProvider).status ==
                          SyncStatusPhase.offline,
                      onSelected: (_) => ref
                          .read(syncStateProvider.notifier)
                          .update(
                            const SyncState(status: SyncStatusPhase.offline),
                          ),
                    ),
                    VitaChip(
                      label: 'Pending (3)',
                      selected: ref.watch(syncStateProvider).status ==
                              SyncStatusPhase.idle &&
                          ref.watch(syncStateProvider).pendingCount > 0,
                      onSelected: (_) => ref
                          .read(syncStateProvider.notifier)
                          .update(
                            const SyncState(
                              status: SyncStatusPhase.idle,
                              pendingCount: 3,
                            ),
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('VitaButton Variants'),
          VitaCard(
            child: Column(
              children: [
                VitaButton(
                  label: 'Filled Primary',
                  icon: Icons.check_circle_outline,
                  isLoading: _buttonLoading,
                  onPressed: () {
                    setState(() => _buttonLoading = true);
                    Future.delayed(const Duration(seconds: 1), () {
                      if (mounted) setState(() => _buttonLoading = false);
                    });
                  },
                ),
                const SizedBox(height: 12),
                VitaButton(
                  label: 'Outlined Secondary',
                  variant: VitaButtonVariant.outlined,
                  onPressed: () {},
                ),
                const SizedBox(height: 12),
                VitaButton(
                  label: 'Destructive Action',
                  variant: VitaButtonVariant.destructive,
                  icon: Icons.delete_outline,
                  onPressed: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('VitaTextField'),
          VitaCard(
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  VitaTextField(
                    label: 'Email Address',
                    controller: _emailController,
                    hintText: 'you@example.com',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: FormValidators.email,
                  ),
                  const SizedBox(height: 16),
                  VitaTextField(
                    label: 'Password',
                    controller: _passwordController,
                    hintText: 'Minimum 6 characters',
                    prefixIcon: Icons.lock_outline,
                    isPassword: true,
                    validator: FormValidators.password,
                  ),
                  const SizedBox(height: 16),
                  VitaButton(
                    label: 'Validate Form',
                    onPressed: () => _formKey.currentState?.validate(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('VitaChip Filter Group'),
          VitaCard(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['All', 'Cardio', 'Strength', 'Mobility']
                  .map(
                    (category) => VitaChip(
                      label: category,
                      selected: _selectedFilter == category,
                      onSelected: (_) =>
                          setState(() => _selectedFilter = category),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('VitaLoader, VitaEmptyState & VitaErrorView'),
          const VitaCard(
            child: VitaLoader(message: 'Syncing your local health logs...'),
          ),
          const SizedBox(height: 12),
          VitaCard(
            child: VitaEmptyState(
              icon: Icons.fitness_center,
              title: 'No workouts logged today',
              message: 'Start a session or log your activity offline.',
              actionLabel: 'Log Workout',
              onAction: () {},
            ),
          ),
          const SizedBox(height: 12),
          VitaCard(
            child: VitaErrorView(
              message: 'Unable to reach Firestore right now.',
              onRetry: () {},
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}
