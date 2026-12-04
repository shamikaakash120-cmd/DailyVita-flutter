import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/vita_error_view.dart';
import '../../../core/widgets/vita_loader.dart';
import '../../../providers/wellness_providers.dart';
import 'widgets/weekly_summary_card.dart';

/// Full-page Weekly Summary view opened from Dashboard's "Your week" card.
class WeeklySummaryScreen extends ConsumerWidget {
  const WeeklySummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(weeklySummaryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Your week')),
      body: summaryAsync.when(
        loading: () => const VitaLoader(message: 'Loading weekly summary...'),
        error: (err, _) => VitaErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(weeklySummaryProvider),
        ),
        data: (summary) => ListView(
          padding: const EdgeInsets.all(AppConstants.pagePadding),
          children: [
            WeeklySummaryCard(summary: summary),
          ],
        ),
      ),
    );
  }
}
