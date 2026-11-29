import 'package:flutter/material.dart';

import '../api_service.dart';
import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../services/local_photo_store.dart';
import '../services/meal_service.dart';
import '../utils/food_labels.dart';
import '../widgets/curry_disambiguation_card.dart';

enum _HistoryFilter { all, last7Days, withCalories }

class MealHistoryScreen extends StatefulWidget {
  const MealHistoryScreen({
    super.key,
    required this.mealService,
    required this.userId,
    this.api,
    this.availableClasses = const [],
    this.showAppBar = true,
    this.onLogsChanged,
    this.onScanMealTap,
    this.referenceDate,
  });

  final MealService mealService;
  final String userId;
  final ApiService? api;
  final List<String> availableClasses;
  final bool showAppBar;
  final VoidCallback? onLogsChanged;
  final VoidCallback? onScanMealTap;
  final DateTime? referenceDate;

  @override
  State<MealHistoryScreen> createState() => _MealHistoryScreenState();
}

class _MealHistoryScreenState extends State<MealHistoryScreen> {
  List<MealLog> _logs = [];
  bool _loading = true;
  String? _error;
  _HistoryFilter _filter = _HistoryFilter.all;
  final Map<String, Future<String?>> _thumbnailFutures = {};

  static const _defaultFoodOptions = [
    'chapati',
    'biryani',
    'dal_tadka',
    'dal_makhani',
    'chicken_tikka',
    'butter_chicken',
    'chicken_tikka_masala',
    'naan',
    'kofta',
    'aloo_gobi',
    'aloo_matar',
    'bhindi_masala',
    'chana_masala',
    'gulab_jamun',
    'jalebi',
    'gajar_ka_halwa',
    'ras_malai',
    'sheer_korma',
  ];

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final logs = await widget.mealService.getMealLogs(widget.userId);
      if (mounted) {
        setState(() {
          _logs = logs;
          _thumbnailFutures.clear();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is MealServiceException
              ? e.message
              : 'Failed to load meal history. Please retry.';
          _loading = false;
        });
      }
    }
  }

  Future<String?> _thumbnailUrlFor(String imagePath) {
    return _thumbnailFutures.putIfAbsent(
      imagePath,
      () => widget.mealService.getThumbnailUrl(imagePath),
    );
  }

  Future<void> _deleteLog(MealLog log) async {
    final s = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteMealLogTitle),
        content: Text(
          s.deleteMealLogConfirm(_label(context, log.confirmedFood)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: Text(s.delete),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await widget.mealService.deleteMealLog(
          log.id,
          imagePath: log.imagePath,
        );
        if (mounted) {
          widget.onLogsChanged?.call();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.mealDeleted)),
          );
          _loadLogs();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                e is MealServiceException ? e.message : 'Failed to delete meal',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _editLog(MealLog log) async {
    final baseChoices = <String>{
      ...widget.availableClasses,
      ..._defaultFoodOptions,
      log.confirmedFood,
    }.toList()
      ..sort();

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditMealDialog(
        log: log,
        foodOptions: baseChoices,
        api: widget.api,
        mealService: widget.mealService,
      ),
    );

    if (saved == true && mounted) {
      widget.onLogsChanged?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.mealLogUpdated)),
      );
      _loadLogs();
    }
  }

  String _label(BuildContext context, String food) {
    if (context.appLanguage == AppLanguage.ur) {
      final ur = foodUrduName(food);
      if (ur.isNotEmpty) return ur;
    }
    return formatFoodLabel(food);
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${months[local.month - 1]} ${local.day}, ${local.year} at $hour:$minute';
  }

  String _dayHeaderLabel(BuildContext context, DateTime day) {
    final s = context.l10n;
    final now = widget.referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    if (day == today) return s.today;
    if (day == yesterday) return s.yesterday;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[day.month - 1]} ${day.day}, ${day.year}';
  }

  List<MealLog> get _filteredLogs {
    final now = widget.referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(const Duration(days: 6));

    return switch (_filter) {
      _HistoryFilter.all => _logs,
      _HistoryFilter.last7Days => _logs.where((log) {
          final local = log.createdAt.toLocal();
          final day = DateTime(local.year, local.month, local.day);
          return !day.isBefore(weekStart) && !day.isAfter(today);
        }).toList(),
      _HistoryFilter.withCalories =>
        _logs.where((log) => log.hasCalories).toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final filtered = _filteredLogs;

    // Group filtered logs by local calendar day preserving newest-first order.
    final grouped = <DateTime, List<MealLog>>{};
    for (final log in filtered) {
      final local = log.createdAt.toLocal();
      final key = DateTime(local.year, local.month, local.day);
      grouped.putIfAbsent(key, () => []).add(log);
    }
    final orderedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _loadLogs,
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.error),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _loadLogs,
                            child: Text(s.retry),
                          ),
                        ],
                      ),
                    ),
                  )
                : _logs.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          const SizedBox(height: 48),
                          Icon(
                            Icons.history_toggle_off,
                            size: 56,
                            color: colors.primary.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            s.emptyHistoryText,
                            textAlign: TextAlign.center,
                          ),
                          if (widget.onScanMealTap != null) ...[
                            const SizedBox(height: 16),
                            Center(
                              child: FilledButton.icon(
                                onPressed: widget.onScanMealTap,
                                icon: const Icon(Icons.camera_alt_outlined),
                                label: Text(s.scanFirstMeal),
                              ),
                            ),
                          ],
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FilterChip(
                                label: Text(s.filterAll(_logs.length)),
                                selected: _filter == _HistoryFilter.all,
                                onSelected: (_) => setState(
                                  () => _filter = _HistoryFilter.all,
                                ),
                              ),
                              FilterChip(
                                label: Text(s.filterLast7Days),
                                selected: _filter == _HistoryFilter.last7Days,
                                onSelected: (_) => setState(
                                  () => _filter = _HistoryFilter.last7Days,
                                ),
                              ),
                              FilterChip(
                                label: Text(s.filterWithCalories),
                                selected: _filter == _HistoryFilter.withCalories,
                                onSelected: (_) => setState(
                                  () => _filter = _HistoryFilter.withCalories,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (filtered.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Center(
                                child: Text(s.noMealsMatchFilter),
                              ),
                            )
                          else
                            for (final day in orderedDays) ...[
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 8,
                                  bottom: 8,
                                  left: 2,
                                  right: 2,
                                ),
                                child: Builder(
                                  builder: (_) {
                                    final dayLogs = grouped[day]!;
                                    final dayCalories = dayLogs
                                        .where((l) => l.hasCalories)
                                        .fold<double>(
                                          0.0,
                                          (sum, l) => sum + l.calories!,
                                        );
                                    return Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _dayHeaderLabel(context, day),
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        Text(
                                          s.dayMealsSummary(
                                            dayLogs.length,
                                            dayCalories.toStringAsFixed(1),
                                          ),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                              for (final log in grouped[day]!) ...[
                                Card(
                                  elevation: 1,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _buildLeadingThumbnail(log, colors),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _label(context, log.confirmedFood),
                                                style:
                                                    theme.textTheme.titleMedium,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                log.hasCalories
                                                    ? '${log.calories!.toStringAsFixed(1)} kcal · ${log.portionGrams.toStringAsFixed(0)} g'
                                                    : '${s.caloriesUnavailable} · ${log.portionGrams.toStringAsFixed(0)} g',
                                                style: TextStyle(
                                                  color: log.hasCalories
                                                      ? colors.primary
                                                      : colors.onSurfaceVariant,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              if (log.portionContextLabel !=
                                                  null) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  log.portionContextLabel!,
                                                  style:
                                                      theme.textTheme.bodySmall,
                                                ),
                                              ],
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatDate(log.createdAt),
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                      color: colors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined),
                                          tooltip: s.editMealTooltip,
                                          onPressed: () => _editLog(log),
                                        ),
                                        IconButton(
                                          icon:
                                              const Icon(Icons.delete_outline),
                                          tooltip: s.deleteMealTooltip,
                                          onPressed: () => _deleteLog(log),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                        ],
                      ),
          );

    if (!widget.showAppBar) return body;

    return Scaffold(
      appBar: AppBar(title: Text(s.mealHistoryTitle)),
      body: body,
    );
  }

  Widget _buildLeadingThumbnail(MealLog log, ColorScheme colors) {
    final fallback = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.restaurant_outlined,
        color: colors.onPrimaryContainer,
      ),
    );

    final exactBytes = LocalMealPhotoStore.getForLog(log.id);
    if (exactBytes != null && exactBytes.length > 100) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          exactBytes,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
    }

    if (log.imagePath != null && log.imagePath!.isNotEmpty) {
      return FutureBuilder<String?>(
        future: _thumbnailUrlFor(log.imagePath!),
        builder: (context, snapshot) {
          final url = snapshot.data;
          if (url != null && url.isNotEmpty) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                url,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            );
          }
          final foodBytes = LocalMealPhotoStore.getForFood(log.confirmedFood);
          if (foodBytes != null && foodBytes.length > 100) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                foodBytes,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            );
          }
          return fallback;
        },
      );
    }

    final foodBytes = LocalMealPhotoStore.getForFood(log.confirmedFood);
    if (foodBytes != null && foodBytes.length > 100) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          foodBytes,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
    }

    return fallback;
  }
}

class _EditMealDialog extends StatefulWidget {
  const _EditMealDialog({
    required this.log,
    required this.foodOptions,
    required this.mealService,
    this.api,
  });

  final MealLog log;
  final List<String> foodOptions;
  final MealService mealService;
  final ApiService? api;

  @override
  State<_EditMealDialog> createState() => _EditMealDialogState();
}

class _EditMealDialogState extends State<_EditMealDialog> {
  late final List<String> _choices = List.of(widget.foodOptions);
  late String _selectedFood = widget.log.confirmedFood;
  late final TextEditingController _weightController;
  String? _dialogError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(
      text: widget.log.portionGrams % 1 == 0
          ? widget.log.portionGrams.toStringAsFixed(0)
          : widget.log.portionGrams.toString(),
    );
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    final s = context.l10n;
    final grams = double.tryParse(_weightController.text.trim());
    if (grams == null || !grams.isFinite || grams <= 0) {
      setState(() => _dialogError = s.enterPositiveWeightShort);
      return;
    }
    if (isCreamyCurryVisualClass(_selectedFood)) {
      setState(() => _dialogError = s.confirmDishBeforeContinue);
      return;
    }

    setState(() {
      _saving = true;
      _dialogError = null;
    });

    try {
      double? newCalories;
      var newStatus = 'unavailable';
      double? newKcalPer100g;
      String? newSourceName;
      String? newSourceRef;

      if (widget.api != null) {
        final estimate = await widget.api!.estimate(_selectedFood, grams);
        if (estimate['status'] == 'estimated') {
          newStatus = 'estimated';
          newCalories = (estimate['calories'] as num).toDouble();
          newKcalPer100g = (estimate['kcal_per_100g'] as num).toDouble();
          newSourceName = estimate['source_name'] as String?;
          newSourceRef = estimate['source_reference'] as String?;
        }
      } else if (_selectedFood == 'chapati') {
        newStatus = 'estimated';
        newKcalPer100g = 259;
        newCalories = 259.0 * grams / 100.0;
        newSourceName = 'Food Composition Table for Pakistan (FAO)';
        newSourceRef = widget.log.sourceReference;
      }

      await widget.mealService.updateMealLog(
        id: widget.log.id,
        confirmedFood: _selectedFood,
        portionGrams: grams,
        calories: newCalories,
        nutritionStatus: newStatus,
        kcalPer100g: newKcalPer100g,
        sourceName: newSourceName,
        sourceReference: newSourceRef,
        preparationContext: widget.log.preparationContext,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (err) {
      if (mounted) {
        setState(() {
          _saving = false;
          _dialogError = err.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final lang = context.appLanguage;
    final isCurryClass = isCreamyCurryVisualClass(_selectedFood);
    return AlertDialog(
      title: Text(s.editMealDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(_selectedFood),
              initialValue: _selectedFood,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: s.confirmedFoodLabel,
                border: const OutlineInputBorder(),
              ),
              items: _choices
                  .map(
                    (f) => DropdownMenuItem(
                      value: f,
                      child: Text(
                        lang == AppLanguage.ur && foodUrduName(f).isNotEmpty
                            ? foodUrduName(f)
                            : formatFoodLabel(f),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _saving
                  ? null
                  : (val) {
                      if (val != null) {
                        setState(() {
                          _selectedFood = val;
                          _dialogError = null;
                        });
                      }
                    },
            ),
            if (isCurryClass)
              CurryDisambiguationCard(
                selectedDish: null,
                onSelectDish: (dish) {
                  setState(() {
                    if (!_choices.contains(dish)) {
                      _choices.add(dish);
                    }
                    _selectedFood = dish;
                    _dialogError = null;
                  });
                },
                onSearchOther: () {},
              ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('editMealWeightField'),
              controller: _weightController,
              enabled: !_saving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.cookedWeightGrams,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_dialogError != null) ...[
              const SizedBox(height: 8),
              Text(
                _dialogError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          key: const Key('saveEditedMealButton'),
          onPressed: _saving ? null : _saveChanges,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(s.saveChanges),
        ),
      ],
    );
  }
}
