import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/food_library.dart';
import '../../../core/widgets/vita_chip.dart';
import '../../../data/local/app_database.dart';
import '../../../data/models/custom_food_model.dart';
import '../../../providers/app_providers.dart';
import 'my_foods_sheet.dart';

/// Modal bottom sheet for searching and picking foods from Favorites, Recent,
/// My Foods, and [FoodLibrary].
class FoodPickerSheet extends ConsumerStatefulWidget {
  const FoodPickerSheet({super.key});

  @override
  ConsumerState<FoodPickerSheet> createState() => _FoodPickerSheetState();
}

class _FoodPickerSheetState extends ConsumerState<FoodPickerSheet> {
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

  bool _matchesQuery(String name, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return name.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = _searchController.text;
    final customFoods =
        ref.watch(customFoodsStreamProvider).value ?? const <CustomFood>[];

    final filteredCustom = _selectedCategory == FoodCategory.all
        ? customFoods.where((f) => _matchesQuery(f.name, query)).toList()
        : const <CustomFood>[];
    final favoriteCustom = filteredCustom.where((f) => f.isFavorite).toList();
    final otherCustom = filteredCustom.where((f) => !f.isFavorite).toList();

    final filteredLibrary = FoodLibrary.search(
      query: query,
      category: _selectedCategory,
    );
    final showRecent = _recentFoods.isNotEmpty &&
        query.trim().isEmpty &&
        _selectedCategory == FoodCategory.all;

    final hasAnyResults = favoriteCustom.isNotEmpty ||
        otherCustom.isNotEmpty ||
        showRecent ||
        filteredLibrary.isNotEmpty;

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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Browse foods',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        builder: (_) => const MyFoodsSheet(),
                      );
                    },
                    icon: const Icon(Icons.star_outline_rounded, size: 18),
                    label: const Text('My Foods'),
                  ),
                ],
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
                child: !hasAnyResults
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
                          if (favoriteCustom.isNotEmpty) ...[
                            _SectionHeader(
                              title: 'Favorites',
                              color: colors.primary,
                            ),
                            ...favoriteCustom.map(
                              (cf) => _FoodPickerTile(
                                item: CustomFoodModel.toFoodItem(cf),
                                isFavorite: true,
                                onToggleFavorite: () => ref
                                    .read(customFoodRepositoryProvider)
                                    .toggleFavorite(cf),
                                onTap: () => Navigator.of(context)
                                    .pop(CustomFoodModel.toFoodItem(cf)),
                              ),
                            ),
                            const Divider(height: 20),
                          ],
                          if (showRecent) ...[
                            _SectionHeader(
                              title: 'Recent',
                              color: colors.primary,
                            ),
                            ..._recentFoods.map(
                              (item) => _FoodPickerTile(
                                item: item,
                                onTap: () => Navigator.of(context).pop(item),
                              ),
                            ),
                            const Divider(height: 20),
                          ],
                          if (otherCustom.isNotEmpty) ...[
                            _SectionHeader(
                              title: 'My Foods',
                              color: colors.primary,
                            ),
                            ...otherCustom.map(
                              (cf) => _FoodPickerTile(
                                item: CustomFoodModel.toFoodItem(cf),
                                isFavorite: false,
                                onToggleFavorite: () => ref
                                    .read(customFoodRepositoryProvider)
                                    .toggleFavorite(cf),
                                onTap: () => Navigator.of(context)
                                    .pop(CustomFoodModel.toFoodItem(cf)),
                              ),
                            ),
                            const Divider(height: 20),
                          ],
                          if (filteredLibrary.isNotEmpty) ...[
                            if (favoriteCustom.isNotEmpty ||
                                showRecent ||
                                otherCustom.isNotEmpty)
                              const _SectionHeader(title: 'Food Library'),
                            ...filteredLibrary.map(
                              (item) => _FoodPickerTile(
                                item: item,
                                onTap: () => Navigator.of(context).pop(item),
                              ),
                            ),
                          ],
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.color});

  final String title;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _FoodPickerTile extends StatelessWidget {
  const _FoodPickerTile({
    required this.item,
    required this.onTap,
    this.isFavorite,
    this.onToggleFavorite,
  });

  final FoodItem item;
  final VoidCallback onTap;
  final bool? isFavorite;
  final VoidCallback? onToggleFavorite;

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
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isFavorite != null && onToggleFavorite != null)
              IconButton(
                tooltip:
                    isFavorite! ? 'Remove favorite' : 'Mark favorite',
                onPressed: onToggleFavorite,
                icon: Icon(
                  isFavorite! ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: isFavorite! ? colors.primary : colors.onSurfaceVariant,
                ),
              ),
            Icon(
              Icons.add_circle_outline,
              color: colors.primary,
            ),
          ],
        ),
      ),
    );
  }
}
