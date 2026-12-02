import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'vita_empty_state.dart';
import 'vita_error_view.dart';
import 'vita_loader.dart';

/// Standardized wrapper for [AsyncValue] that guarantees loading, error,
/// and optional empty states are always rendered gracefully.
class AsyncValueWidget<T> extends StatelessWidget {
  const AsyncValueWidget({
    super.key,
    required this.value,
    required this.data,
    this.isEmpty,
    this.emptyTitle = 'Nothing here yet',
    this.emptyMessage = 'Your entries will appear here once added.',
    this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final bool Function(T data)? isEmpty;
  final String emptyTitle;
  final String emptyMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => const VitaLoader(),
      error: (error, _) => VitaErrorView(
        message: error.toString(),
        onRetry: onRetry,
      ),
      data: (resolved) {
        if (isEmpty != null && isEmpty!(resolved)) {
          return VitaEmptyState(
            title: emptyTitle,
            message: emptyMessage,
          );
        }
        return data(resolved);
      },
    );
  }
}
