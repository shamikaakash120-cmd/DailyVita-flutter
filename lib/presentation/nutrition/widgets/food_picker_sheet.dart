import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/food_library.dart';
import '../../../core/widgets/vita_chip.dart';

/// Modal bottom sheet for searching and picking foods from [FoodLibrary].
class FoodPickerSheet extends StatefulWidget {
  const FoodPickerSheet({super.key});

  @override
  State<FoodPickerSheet> createState() => _FoodPickerSheetState();
}

class _FoodPickerSheetState extends State<FoodPickerSheet> {
  final _searchController = TextEditingController();
  FoodCategory _selectedCategory = FoodCategory.all;
  List<FoodItem> _recentFoods = const [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final recent = await RecentFoodsStore.loadRecent();
    if (mounted) {
      setState(() => _recentFoods = recent);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = _searchController.text;
    final filtered = FoodLibrary.search(
      query: query,
      category: _selectedCategory,
    );
    final showRecent =
        _recentFoods.isNotEmpty &&
        query.trim().isEmpty &&
        _selectedCategory == FoodCategory.all;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppConstants.pagePadding,
            right: AppConstants.pagePadding,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Browse foods',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchController,
                autofocus: false,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search foods (e.g. Chicken, Kottu, Dhal)...',
                  prefixIcon: const Icon(Icons.search_outlined),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_outlined),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: AppConstants.minTouchTarget,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: FoodCategory.values.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final category = FoodCategory.values[index];
                    return VitaChip(
                      label: category.label,
                      selected: _selectedCategory == category,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = category),
                    );
                  },
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Nutrition values are approximate standard averages.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No matching foods found.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView(
                        controller: scrollController,
                        children: [
                          if (showRecent) ...[
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                'Recent',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                            ..._recentFoods.map(
                              (item) => _FoodPickerTile(
                                item: item,
                                onTap: () => Navigator.of(context).pop(item),
                              ),
                            ),
                            const Divider(height: 20),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                'All foods',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          ...filtered.map(
                            (item) => _FoodPickerTile(
                              item: item,
                              onTap: () => Navigator.of(context).pop(item),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FoodPickerTile extends StatelessWidget {
  const _FoodPickerTile({
    required this.item,
    required this.onTap,
  });

  final FoodItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final defaultScaled = item.scaleFor(item.defaultAmount, item.defaultUnit);
    final portionLabel = item.defaultUnit.formatAmount(item.defaultAmount);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppConstants.minTouchTarget),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        onTap: onTap,
        title: Text(
          item.name,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '$portionLabel • ${defaultScaled.calories} kcal '
          '(P ${defaultScaled.proteinG.round()}g, '
          'C ${defaultScaled.carbsG.round()}g, '
          'F ${defaultScaled.fatG.round()}g)',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        trailing: Icon(
          Icons.add_circle_outline,
          color: colors.primary,
        ),
      ),
    );
  }
}
