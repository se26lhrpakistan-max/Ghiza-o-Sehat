import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../utils/food_labels.dart';

class FoodSearchDialog extends StatefulWidget {
  const FoodSearchDialog({
    super.key,
    required this.classes,
    this.selected,
  });

  final List<String> classes;
  final String? selected;

  static Future<String?> show(
    BuildContext context, {
    required List<String> classes,
    String? selected,
  }) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => FoodSearchDialog(
        classes: classes,
        selected: selected,
      ),
    );
  }

  @override
  State<FoodSearchDialog> createState() => _FoodSearchDialogState();
}

class _FoodSearchDialogState extends State<FoodSearchDialog> {
  final _searchController = TextEditingController();
  late List<String> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = widget.classes;
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final query = _searchController.text;
    setState(() {
      _filtered = query.trim().isEmpty
          ? widget.classes
          : widget.classes
              .where((food) => matchesFoodQuery(food, query))
              .toList();
    });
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
    final s = context.l10n;
    final lang = context.appLanguage;
    return AlertDialog(
      title: Text(s.searchSelectFoodTitle),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: s.searchFoodHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _filtered.isEmpty
                  ? Center(
                      child: Text(s.noMatchingFoods),
                    )
                  : ListView.builder(
                      itemCount: _filtered.length,
                      itemBuilder: (ctx, index) {
                        final food = _filtered[index];
                        final isSelected = food == widget.selected;
                        final urdu = foodUrduName(food);
                        final verified = hasVerifiedNutrition(food);
                        final primaryTitle = lang == AppLanguage.ur && urdu.isNotEmpty
                            ? urdu
                            : formatFoodTitle(food);
                        final secondarySubtitle = lang == AppLanguage.ur
                            ? formatFoodTitle(food)
                            : urdu;

                        return ListTile(
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  primaryTitle,
                                  style: TextStyle(
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isSelected ? colors.primary : null,
                                  ),
                                ),
                              ),
                              if (verified)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.primaryContainer,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    s.verifiedKcalBadge,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onPrimaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: secondarySubtitle.isNotEmpty
                              ? Text(secondarySubtitle)
                              : null,
                          trailing: isSelected
                              ? Icon(Icons.check, color: colors.primary)
                              : null,
                          onTap: () => Navigator.of(ctx).pop(food),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
      ],
    );
  }
}
