import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api_service.dart';
import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../services/meal_service.dart';
import '../services/weekly_summary_service.dart';
import '../utils/food_labels.dart';
import '../widgets/server_settings_dialog.dart';
import 'meal_history_screen.dart';
import 'scan_meal_screen.dart';
import 'chat_screen.dart';
import 'weekly_summary_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.user,
    required this.onSignOut,
    required this.mealService,
    this.api,
    this.pickPhoto,
  });

  final AppUser user;
  final Future<void> Function() onSignOut;
  final MealService mealService;
  final ApiService? api;
  final Future<XFile?> Function()? pickPhoto;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ApiService _api = widget.api ?? ApiService();
  int _selectedIndex = 0;
  int _historyVersion = 0;
  int _weeklyVersion = 0;

  List<String> _classes = [];
  List<MealLog> _recentLogs = [];
  bool _loadingHome = true;
  bool? _backendOnline;
  int? _backendClassesCount;

  @override
  void initState() {
    super.initState();
    _refreshHomeData();
    _checkBackendHealth();
  }

  @override
  void dispose() {
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _refreshHomeData() async {
    setState(() => _loadingHome = true);
    try {
      final logs = await widget.mealService.getMealLogs(widget.user.id);
      if (mounted) {
        setState(() {
          _recentLogs = logs;
          _loadingHome = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingHome = false);
    }
  }

  Future<void> _checkBackendHealth() async {
    try {
      final data = await _api.health();
      if (mounted) {
        setState(() {
          _backendOnline = data['status'] == 'healthy';
          _backendClassesCount = (data['classes_count'] as num?)?.toInt() ?? 36;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _backendOnline = false;
          _backendClassesCount = null;
        });
      }
    }
  }

  void _onMealsMutated() {
    setState(() {
      _historyVersion++;
      _weeklyVersion++;
    });
    _refreshHomeData();
  }

  Future<void> _openServerSettings() async {
    final updated = await ServerSettingsDialog.show(context, api: _api);
    if (updated == true && mounted) {
      await _checkBackendHealth();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final currentLang = context.appLanguage;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [
          AppLanguageMenuButton(tooltip: s.languageTooltip),
          IconButton(
            key: const Key('serverSettingsButton'),
            tooltip: s.serverSettings,
            icon: const Icon(Icons.settings_ethernet),
            onPressed: _openServerSettings,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(
              child: Text(
                widget.user.displayName,
                key: const Key('signedInUserName'),
                style: theme.textTheme.labelLarge,
              ),
            ),
          ),
          IconButton(
            key: const Key('signOutButton'),
            tooltip: s.signOut,
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildHomeTab(context, colors, theme),
          MealScreen(
            api: _api,
            pickPhoto: widget.pickPhoto,
            user: widget.user,
            mealService: widget.mealService,
            showAppBar: false,
            onMealSaved: _onMealsMutated,
            onViewHistory: () => setState(() => _selectedIndex = 2),
            onClassesLoaded: (classes) {
              if (mounted) {
                setState(() {
                  _classes = classes;
                  _backendOnline = true;
                  _backendClassesCount = classes.length;
                });
              }
            },
          ),
          MealHistoryScreen(
            key: ValueKey(_historyVersion),
            mealService: widget.mealService,
            userId: widget.user.id,
            api: _api,
            availableClasses: _classes,
            showAppBar: false,
            onLogsChanged: _onMealsMutated,
            onScanMealTap: () => setState(() => _selectedIndex = 1),
          ),
          WeeklySummaryScreen(
            key: ValueKey(_weeklyVersion),
            mealService: widget.mealService,
            userId: widget.user.id,
            api: _api,
            preferredLanguage: currentLang.code,
            showAppBar: false,
            onScanMealTap: () => setState(() => _selectedIndex = 1),
          ),
          ChatScreen(
            api: _api,
            mealService: widget.mealService,
            userId: widget.user.id,
            preferredLanguage: currentLang.code,
            showAppBar: false,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == 0) _refreshHomeData();
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: s.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.camera_alt_outlined),
            selectedIcon: const Icon(Icons.camera_alt),
            label: s.navScan,
          ),
          NavigationDestination(
            icon: const Icon(Icons.history_outlined),
            selectedIcon: const Icon(Icons.history),
            label: s.navHistory,
          ),
          NavigationDestination(
            icon: const Icon(Icons.bar_chart_outlined),
            selectedIcon: const Icon(Icons.bar_chart),
            label: s.navWeekly,
          ),
          NavigationDestination(
            icon: const Icon(Icons.auto_awesome_outlined),
            selectedIcon: const Icon(Icons.auto_awesome),
            label: s.navCoach,
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab(
    BuildContext context,
    ColorScheme colors,
    ThemeData theme,
  ) {
    final s = context.l10n;
    final currentLang = context.appLanguage;
    final todaySummary = computeTodaySummary(_recentLogs);
    final previewLogs = _recentLogs.take(3).toList();
    final backendStatusText = _backendOnline == null
        ? s.checkingBackend
        : _backendOnline == true
            ? s.backendConnected(_backendClassesCount ?? 36)
            : s.backendOffline(_api.baseUrl);

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([_refreshHomeData(), _checkBackendHealth()]);
      },
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: colors.primaryContainer.withValues(alpha: 0.55),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.understandYourMeal,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      ActionChip(
                        key: const Key('homeLanguageChip'),
                        avatar: const Icon(Icons.translate, size: 16),
                        label: Text(currentLang.displayLabel),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          final nextIndex =
                              (AppLanguage.values.indexOf(currentLang) + 1) %
                                  AppLanguage.values.length;
                          context.setAppLanguage(AppLanguage.values[nextIndex]);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.welcomeHomeSubtitle(widget.user.displayName),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        key: const Key('homeScanMealButton'),
                        onPressed: () => setState(() => _selectedIndex = 1),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(s.scanAMeal),
                      ),
                      FilledButton.tonalIcon(
                        key: const Key('homeOpenCoachButton'),
                        onPressed: () => setState(() => _selectedIndex = 4),
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: Text(s.askAiCoach),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    _backendOnline == true
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                    color: _backendOnline == true
                        ? colors.primary
                        : colors.error,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      backendStatusText,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  if (_backendOnline != true)
                    TextButton(
                      onPressed: _openServerSettings,
                      child: Text(s.configure),
                    ),
                  IconButton(
                    tooltip: s.recheckBackend,
                    icon: const Icon(Icons.refresh, size: 18),
                    onPressed: _checkBackendHealth,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.todaysSummary,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _HomeStat(
                          label: s.mealsToday,
                          value: '${todaySummary.mealCount}',
                        ),
                      ),
                      Expanded(
                        child: _HomeStat(
                          label: s.verifiedCalories,
                          value:
                              '${todaySummary.totalCalories.toStringAsFixed(1)} kcal',
                        ),
                      ),
                      Expanded(
                        child: _HomeStat(
                          label: s.cookedWeight,
                          value:
                              '${todaySummary.totalGrams.toStringAsFixed(0)} g',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.recentMeals,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () => setState(() => _selectedIndex = 2),
                    child: Text(s.viewAll),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _selectedIndex = 3),
                    child: Text(s.weeklyAnalytics),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_loadingHome)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (previewLogs.isEmpty)
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  s.noMealsHomeEmpty,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            for (final log in previewLogs)
              Card.outlined(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.restaurant, color: colors.primary),
                  title: Text(localizedFoodName(log.confirmedFood, currentLang)),
                  subtitle: Text(
                    log.hasCalories
                        ? '${log.calories!.toStringAsFixed(1)} kcal · ${log.portionGrams.toStringAsFixed(0)} g'
                        : '${s.caloriesUnavailable} · ${log.portionGrams.toStringAsFixed(0)} g',
                  ),
                  trailing: Icon(
                    currentLang.isRtl ? Icons.chevron_left : Icons.chevron_right,
                  ),
                  onTap: () => setState(() => _selectedIndex = 2),
                ),
              ),
        ],
      ),
    );
  }
}

class _HomeStat extends StatelessWidget {
  const _HomeStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
