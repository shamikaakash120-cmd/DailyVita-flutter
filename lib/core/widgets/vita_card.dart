import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

/// Standard surface card following DailyVita's 16px radius and border tokens.
class VitaCard extends StatelessWidget {
  const VitaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppConstants.pagePadding),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppConstants.cardRadius),
              child: content,
            )
          : content,
    );
  }
}
