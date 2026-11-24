import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../utils/food_labels.dart';

class CurryDisambiguationCard extends StatelessWidget {
  const CurryDisambiguationCard({
    super.key,
    required this.onSelectDish,
    required this.onSearchOther,
    this.selectedDish,
  });

  final ValueChanged<String> onSelectDish;
  final VoidCallback onSearchOther;
  final String? selectedDish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final lang = context.appLanguage;
    final hasSelection = selectedDish == 'butter_chicken' ||
        selectedDish == 'chicken_tikka_masala';

    return Card(
      color: hasSelection
          ? colors.primaryContainer.withValues(alpha: 0.3)
          : colors.errorContainer.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: hasSelection
              ? colors.primary.withValues(alpha: 0.5)
              : colors.error.withValues(alpha: 0.45),
        ),
      ),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  hasSelection ? Icons.check_circle_outline : Icons.info_outline,
                  color: hasSelection ? colors.primary : colors.error,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.specificDishConfirmation,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: hasSelection ? colors.primary : colors.error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              hasSelection
                  ? s.confirmedCurryMessage(
                      localizedFoodName(selectedDish!, lang),
                    )
                  : s.disambiguateCurryMessage,
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  avatar: Icon(
                    selectedDish == 'butter_chicken'
                        ? Icons.check
                        : Icons.restaurant,
                    size: 16,
                  ),
                  label: Text(localizedFoodName('butter_chicken', lang)),
                  selected: selectedDish == 'butter_chicken',
                  onSelected: (_) => onSelectDish('butter_chicken'),
                ),
                ChoiceChip(
                  avatar: Icon(
                    selectedDish == 'chicken_tikka_masala'
                        ? Icons.check
                        : Icons.restaurant_menu,
                    size: 16,
                  ),
                  label: Text(localizedFoodName('chicken_tikka_masala', lang)),
                  selected: selectedDish == 'chicken_tikka_masala',
                  onSelected: (_) => onSelectDish('chicken_tikka_masala'),
                ),
                ActionChip(
                  avatar: const Icon(Icons.search, size: 16),
                  label: Text(s.otherSearch),
                  onPressed: onSearchOther,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
