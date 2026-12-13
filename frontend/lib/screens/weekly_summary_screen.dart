import '../api_service.dart';
import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../services/meal_service.dart';
import '../services/weekly_summary_service.dart';
import '../utils/food_labels.dart';
import '../widgets/hover_pop.dart';

class WeeklySummaryScreen extends StatefulWidget {
  const WeeklySummaryScreen({
    super.key,
    required this.mealService,
    required this.userId,
    this.api,
    this.preferredLanguage = 'en',
    this.showAppBar = false,
    this.onScanMealTap,
    this.referenceDate,
  });

  final MealService mealService;
  final String userId;
  final ApiService? api;
  final String preferredLanguage;
  final bool showAppBar;
  final VoidCallback? onScanMealTap;
  final DateTime? referenceDate;

  @override
  State<WeeklySummaryScreen> createState() => WeeklySummaryScreenState();
}

class WeeklySummaryScreenState extends State<WeeklySummaryScreen> {
  List<MealLog> _logs = [];
  bool _loading = true;
  String? _error;
  int _weekOffset = 0;
  WeeklyNarrative? _narrative;
  bool _narrating = false;
  String? _narrativeError;
  late String _narrativeLanguage = normalizeAiLanguage(
    widget.preferredLanguage,
  );
  String? _lastObservedScopeLanguage;
  ApiService? _ownedApi;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scopeLang = AppLanguageScope.maybeOf(context)?.language.code;
    if (scopeLang != null && _lastObservedScopeLanguage != scopeLang) {
      final previous = _lastObservedScopeLanguage;
      _lastObservedScopeLanguage = scopeLang;
      final normalized = normalizeAiLanguage(scopeLang);
      if (_narrativeLanguage != normalized) {
        _narrativeLanguage = normalized;
        if (previous != null && _narrative != null && !_narrating) {
          final summary = computeWeeklySummary(_logs, windowEnd: _windowEnd);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _narrateWeek(summary);
          });
        }
      }
    }
  }

  @override
  void didUpdateWidget(covariant WeeklySummaryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferredLanguage != widget.preferredLanguage) {
      final normalized = normalizeAiLanguage(widget.preferredLanguage);
      if (_narrativeLanguage != normalized) {
        _narrativeLanguage = normalized;
        if (_narrative != null && !_narrating) {
          final summary = computeWeeklySummary(_logs, windowEnd: _windowEnd);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _narrateWeek(summary);
          });
        }
      }
    }
  }

  @override
  void dispose() {
    _ownedApi?.close();
    super.dispose();
  }

  Future<void> reload() async {
    setState(() {
      _loading = true;
      _error = null;
      _narrative = null;
      _narrativeError = null;
    });
    try {
      final logs = await widget.mealService.getMealLogs(widget.userId);
      if (mounted) {
        setState(() {
          _logs = logs;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is MealServiceException
              ? e.message
              : 'Failed to load weekly analytics. Please retry.';
          _loading = false;
        });
      }
    }
  }

  DateTime get _windowEnd {
    final base = widget.referenceDate ?? DateTime.now();
    return DateTime(base.year, base.month, base.day)
        .subtract(Duration(days: _weekOffset * 7));
  }

  String _formatRange(DateTime start, DateTime end) {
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
    return '${months[start.month - 1]} ${start.day} – ${months[end.month - 1]} ${end.day}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final isRtl = context.appLanguage.isRtl;
    final summary = computeWeeklySummary(_logs, windowEnd: _windowEnd);

    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: reload,
            child: _error != null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 48),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.error),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: OutlinedButton(
                          onPressed: reload,
                          child: Text(s.retry),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card.outlined(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              HoverPop(
                                scale: 1.15,
                                child: IconButton(
                                  key: const Key('prevWeekButton'),
                                  tooltip: s.prev7Days,
                                  icon: Icon(
                                    isRtl
                                        ? Icons.chevron_right
                                        : Icons.chevron_left,
                                  ),
                                  onPressed: () => setState(() {
                                    _weekOffset++;
                                    _narrative = null;
                                    _narrativeError = null;
                                  }),
                                ),
                              ),
                              Column(
                                children: [
                                  Text(
                                    _weekOffset == 0
                                        ? s.last7DaysTitle
                                        : s.sevenDayWindow,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(color: colors.primary),
                                  ),
                                  Text(
                                    _formatRange(
                                      summary.windowStart,
                                      summary.windowEnd,
                                    ),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              HoverPop(
                                scale: 1.15,
                                child: IconButton(
                                  key: const Key('nextWeekButton'),
                                  tooltip: s.next7Days,
                                  icon: Icon(
                                    isRtl
                                        ? Icons.chevron_left
                                        : Icons.chevron_right,
                                  ),
                                  onPressed: _weekOffset == 0
                                      ? null
                                      : () => setState(() {
                                            _weekOffset--;
                                            _narrative = null;
                                            _narrativeError = null;
                                          }),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (summary.totalMeals == 0)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.bar_chart_rounded,
                                  size: 48,
                                  color: colors.primary.withValues(alpha: 0.6),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  s.noMealsInWindow,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  onPressed: widget.onScanMealTap ?? () {},
                                  icon: const Icon(Icons.camera_alt_outlined),
                                  label: const Text('Scan a Meal'),
                                ),
                              ],
                            ),
                          ),
                        )
                      else ...[
                        _buildKpiGrid(context, summary),
                        const SizedBox(height: 16),
                        _buildDailyChartCard(context, summary),
                        const SizedBox(height: 16),
                        _buildFrequentFoodsCard(context, summary),
                        const SizedBox(height: 16),
                        _buildAiWeeklyCoachCard(context, summary),
                        const SizedBox(height: 12),
                        Card.outlined(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.calculate_outlined,
                                  size: 18,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    s.deterministicSummaryNote,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          );

    if (!widget.showAppBar) return body;

    return Scaffold(
      appBar: AppBar(title: Text(s.weeklyAnalyticsTitle)),
      body: body,
    );
  }

  Future<void> _narrateWeek(WeeklySummary summary) async {
    if (_narrating) return;
    setState(() {
      _narrating = true;
      _narrativeError = null;
    });
    final api = widget.api ?? (_ownedApi ??= ApiService());
    try {
      final result = await api.weeklyExplanation(
        summary: summary,
        language: _narrativeLanguage,
      );
      if (!mounted) return;
      setState(() => _narrative = result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _narrativeError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _narrativeError =
            'Could not generate weekly insights right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _narrating = false);
      }
    }
  }

  Widget _buildAiWeeklyCoachCard(
    BuildContext context,
    WeeklySummary summary,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final narrative = _narrative;

    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: colors.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.aiWeeklyInsights,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              s.aiWeeklySubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (AppLanguageScope.maybeOf(context) == null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final entry in kAiLanguageLabels.entries)
                    ChoiceChip(
                      key: Key('weeklyLangChip_${entry.key}'),
                      label: Text(entry.value),
                      selected: _narrativeLanguage == entry.key,
                      onSelected: _narrating
                          ? null
                          : (_) =>
                              setState(() => _narrativeLanguage = entry.key),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              key: const Key('narrateWeeklyButton'),
              onPressed: _narrating ? null : () => _narrateWeek(summary),
              icon: _narrating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.summarize_outlined),
              label: Text(
                _narrating
                    ? s.generatingWeeklyInsights
                    : narrative == null
                        ? s.narrateWeeklyStats
                        : s.refreshWeeklyInsights,
              ),
            ),
            if (_narrativeError != null) ...[
              const SizedBox(height: 8),
              Text(
                _narrativeError!,
                style: TextStyle(color: colors.error, fontSize: 13),
              ),
            ],
            if (narrative != null) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('weeklyNarrativeCard'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Directionality(
                  textDirection: narrative.language == 'ur'
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        narrative.headline,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (narrative.highlights.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final item in narrative.highlights)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('• $item'),
                          ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        narrative.nextWeekFocus,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        narrative.disclaimer,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKpiGrid(BuildContext context, WeeklySummary summary) {
    final s = context.l10n;
    final rangeSubtitle = (summary.minDailyCalories != null &&
            summary.maxDailyCalories != null)
        ? s.rangeSubtitle(
            summary.minDailyCalories!.toStringAsFixed(1),
            summary.maxDailyCalories!.toStringAsFixed(1),
          )
        : s.noVerifiedCalorieDays;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: s.loggedMealsKpi,
                value: '${summary.totalMeals}',
                subtitle: s.verifiedUnestimatedSubtitle(
                  summary.estimatedMealsCount,
                  summary.unavailableMealsCount,
                ),
                icon: Icons.restaurant,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiCard(
                label: s.weeklyCaloriesKpi,
                value: '${summary.totalCalories.toStringAsFixed(1)} kcal',
                subtitle: s.verifiedMealsOnly,
                icon: Icons.local_fire_department_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: s.dailyAverageKpi,
                value:
                    '${summary.averageDailyCaloriesActive.toStringAsFixed(1)} kcal',
                subtitle: rangeSubtitle,
                icon: Icons.trending_up,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiCard(
                label: s.foodVarietyKpi,
                value: s.dishCountValue(summary.varietyCount),
                subtitle: s.gramsLoggedSubtitle(
                  summary.totalGrams.toStringAsFixed(0),
                ),
                icon: Icons.category_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDailyChartCard(BuildContext context, WeeklySummary summary) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final maxKcal = summary.dailyBreakdown
        .map((d) => d.totalCalories)
        .fold<double>(0.0, (a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.dailyVerifiedCalories,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in summary.dailyBreakdown)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              day.totalCalories > 0
                                  ? day.totalCalories.toStringAsFixed(0)
                                  : '0',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: day.totalCalories > 0
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: maxKcal > 0 && day.totalCalories > 0
                                      ? (day.totalCalories / maxKcal)
                                          .clamp(0.08, 1.0)
                                      : 0.04,
                                  child: Container(
                                    width: double.infinity,
                                    decoration: BoxDecoration(
                                      color: day.totalCalories > 0
                                          ? colors.primary
                                          : day.mealCount > 0
                                              ? colors.secondaryContainer
                                              : colors.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              s.shortDayName(day.date.weekday),
                              style: theme.textTheme.labelSmall,
                            ),
                            Text(
                              '${day.mealCount}m',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFrequentFoodsCard(BuildContext context, WeeklySummary summary) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final lang = context.appLanguage;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.mostFrequentFoods,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            for (final item in summary.mostFrequentFoods) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lang == AppLanguage.ur
                                ? localizedFoodName(item.food, lang)
                                : foodUrduName(item.food).isNotEmpty
                                    ? '${formatFoodTitle(item.food)} (${foodUrduName(item.food)})'
                                    : formatFoodTitle(item.food),
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        Chip(
                          label: Text('${item.count}x'),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: (item.sharePercent / 100.0).clamp(0.0, 1.0),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.totalCalories != null
                          ? '${item.totalGrams.toStringAsFixed(0)} g · ${item.totalCalories!.toStringAsFixed(1)} kcal'
                          : '${item.totalGrams.toStringAsFixed(0)} g · ${s.caloriesUnavailable}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: colors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
