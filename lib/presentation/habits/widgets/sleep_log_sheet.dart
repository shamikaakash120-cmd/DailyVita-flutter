import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/vita_button.dart';
import '../../../core/widgets/vita_card.dart';
import '../../dashboard/dashboard_view_model.dart';

class SleepLogResult {
  const SleepLogResult({
    this.hours,
    this.date,
    this.deleted = false,
  });

  final double? hours;
  final DateTime? date;
  final bool deleted;
}

/// Modal bottom sheet for logging, editing, or deleting a sleep entry.
class SleepLogSheet extends StatefulWidget {
  const SleepLogSheet({
    super.key,
    this.initialHours = 7.5,
    this.initialDate,
    this.hasExisting = false,
  });

  final double initialHours;
  final DateTime? initialDate;
  final bool hasExisting;

  @override
  State<SleepLogSheet> createState() => _SleepLogSheetState();
}

class _SleepLogSheetState extends State<SleepLogSheet> {
  late double _hours;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _hours = widget.initialHours.clamp(0.0, 14.0);
    _date = widget.initialDate ?? DateTime.now();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _date = DateTime(picked.year, picked.month, picked.day, 8, 0);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final formatted = DashboardViewModel.formatSleepDuration(_hours);
    final dateLabel = DateFormat('EEE, d MMM yyyy').format(_date);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.pagePadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Log sleep',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                formatted == 'Not logged' ? '0h 0m' : formatted,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            ),
            Slider(
              value: _hours,
              min: 0,
              max: 14,
              divisions: 28,
              label: formatted == 'Not logged' ? '0h 0m' : formatted,
              onChanged: (value) => setState(() => _hours = value),
            ),
            const SizedBox(height: 8),
            VitaCard(
              onTap: _pickDate,
              semanticLabel: 'Sleep date: $dateLabel',
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(dateLabel, style: theme.textTheme.bodyMedium),
                  ),
                  Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: VitaButton(
                    label: 'Cancel',
                    variant: VitaButtonVariant.outlined,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: VitaButton(
                    label: 'Save',
                    onPressed: () => Navigator.of(context).pop(
                      SleepLogResult(hours: _hours, date: _date),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.hasExisting) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(
                  const SleepLogResult(deleted: true),
                ),
                child: Text(
                  'Delete entry',
                  style: TextStyle(color: colors.error),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
