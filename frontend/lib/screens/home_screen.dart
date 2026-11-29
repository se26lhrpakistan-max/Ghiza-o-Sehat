import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api_service.dart';
import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../services/local_photo_store.dart';
import '../services/meal_service.dart';
import '../services/weekly_summary_service.dart';
import '../utils/food_labels.dart';
import '../widgets/dish_plate_art.dart';
import '../widgets/food_search_dialog.dart';
import '../widgets/hover_pop.dart';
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
    this.auth,
    this.api,
    this.pickPhoto,
  });

  final AppUser user;
  final Future<void> Function() onSignOut;
  final MealService mealService;
  final AuthService? auth;
  final ApiService? api;
  final Future<XFile?> Function()? pickPhoto;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final ApiService _api = widget.api ?? ApiService();
  int _selectedIndex = 0;
  int _historyVersion = 0;
  int _weeklyVersion = 0;

  List<String> _classes = [];
  List<MealLog> _recentLogs = [];
  final Map<String, Future<String?>> _thumbnailFutures = {};
  final Map<String, Uint8List> _sessionPhotosByLogId = {};
  final Map<String, Uint8List> _sessionPhotosByFood = {};
  bool _loadingHome = true;
  bool? _backendOnline;
  int? _backendClassesCount;

  Future<String?> _thumbnailUrlFor(String imagePath) {
    return _thumbnailFutures.putIfAbsent(
      imagePath,
      () => widget.mealService.getThumbnailUrl(imagePath),
    );
  }

  Uint8List? _localPhotoFor(MealLog? log) {
    if (log == null) return null;
    return _sessionPhotosByLogId[log.id] ??
        LocalMealPhotoStore.getForLog(log.id) ??
        _sessionPhotosByFood[log.confirmedFood] ??
        LocalMealPhotoStore.getForFood(log.confirmedFood);
  }

  Widget _buildFeaturedDishPlate(MealLog? log, String dishName, double size) {
    final exactLogBytes =
        log == null ? null : (_sessionPhotosByLogId[log.id] ?? LocalMealPhotoStore.getForLog(log.id));
    if (exactLogBytes != null && exactLogBytes.length > 100) {
      return DishPlateArt(
        dishName: dishName,
        size: size,
        imageBytes: exactLogBytes,
      );
    }

    final imagePath = log?.imagePath;
    if (imagePath != null && imagePath.isNotEmpty) {
      return FutureBuilder<String?>(
        future: _thumbnailUrlFor(imagePath),
        builder: (context, snapshot) {
          final fallbackBytes = _localPhotoFor(log);
          return DishPlateArt(
            dishName: dishName,
            size: size,
            imageUrl: snapshot.data,
            imageBytes: (snapshot.data == null || snapshot.data!.isEmpty)
                ? fallbackBytes
                : null,
          );
        },
      );
    }

    final foodBytes = _localPhotoFor(log);
    return DishPlateArt(
      dishName: dishName,
      size: size,
      imageBytes: foodBytes,
    );
  }

  Widget _buildRecentMealAvatar(MealLog log, ColorScheme colors) {
    final fallback = Container(
      width: 44,
      height: 44,
      decoration: const BoxDecoration(
        color: Color(0xFFF3F7ED),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.restaurant, color: colors.primary, size: 20),
    );

    final exactBytes =
        _sessionPhotosByLogId[log.id] ?? LocalMealPhotoStore.getForLog(log.id);
    if (exactBytes != null && exactBytes.length > 100) {
      return ClipOval(
        child: Image.memory(
          exactBytes,
          width: 44,
          height: 44,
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
            return ClipOval(
              child: Image.network(
                url,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            );
          }
          final foodBytes = _localPhotoFor(log);
          if (foodBytes != null && foodBytes.length > 100) {
            return ClipOval(
              child: Image.memory(
                foodBytes,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            );
          }
          return fallback;
        },
      );
    }

    final foodBytes = _localPhotoFor(log);
    if (foodBytes != null && foodBytes.length > 100) {
      return ClipOval(
        child: Image.memory(
          foodBytes,
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
    }

    return fallback;
  }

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
          _thumbnailFutures.clear();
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

  Future<void> _openChangePasswordDialog() async {
    final auth = widget.auth;
    if (auth == null) return;
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? err;
    bool busy = false;
    bool obscureNew = true;
    bool obscureConfirm = true;

    try {
      final updated = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            final s = ctx.l10n;
            return AlertDialog(
              title: Text(s.changePassword),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (err != null) ...[
                      Text(
                        err!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextFormField(
                      key: const Key('changeNewPasswordField'),
                      controller: passCtrl,
                      enabled: !busy,
                      obscureText: obscureNew,
                      decoration: InputDecoration(
                        labelText: s.newPasswordLabel,
                        helperText: s.minEightChars,
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          key: const Key('toggleChangeNewPassword'),
                          tooltip: obscureNew ? s.showPassword : s.hidePassword,
                          icon: Icon(
                            obscureNew
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setDialogState(
                            () => obscureNew = !obscureNew,
                          ),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return s.enterAPasswordError;
                        if (v.length < 8) return s.passwordLengthError;
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('changeConfirmPasswordField'),
                      controller: confirmCtrl,
                      enabled: !busy,
                      obscureText: obscureConfirm,
                      decoration: InputDecoration(
                        labelText: s.confirmPassword,
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          key: const Key('toggleChangeConfirmPassword'),
                          tooltip:
                              obscureConfirm ? s.showPassword : s.hidePassword,
                          icon: Icon(
                            obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setDialogState(
                            () => obscureConfirm = !obscureConfirm,
                          ),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return s.confirmPasswordError;
                        if (v != passCtrl.text) return s.passwordsDoNotMatch;
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.of(ctx).pop(false),
                  child: Text(s.cancel),
                ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() {
                            busy = true;
                            err = null;
                          });
                          try {
                            await auth.updatePassword(
                              newPassword: passCtrl.text,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop(true);
                          } catch (e) {
                            setDialogState(() {
                              busy = false;
                              err = e is AuthFailure
                                  ? e.message
                                  : 'Could not update password.';
                            });
                          }
                        },
                  child: Text(s.updatePassword),
                ),
              ],
            );
          },
        ),
      );
      if (updated == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.passwordUpdatedSuccess)),
        );
      }
    } finally {
      passCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  Future<void> _openServerSettings() async {
    final updated = await ServerSettingsDialog.show(context, api: _api);
    if (updated == true && mounted) {
      await _checkBackendHealth();
    }
  }

  Future<void> _openFoodSearch() async {
    final classes = _classes.isNotEmpty ? _classes : kFoodCatalog.keys.toList();
    final selected = await FoodSearchDialog.show(
      context,
      classes: classes,
      selected: null,
    );
    if (selected != null && mounted) {
      setState(() => _selectedIndex = 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final currentLang = AppLanguageScope.maybeOf(context)?.language ??
        AppLanguage.fromCode(widget.user.preferredLanguage);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF7F6F2),
      drawer: _buildNavigationDrawer(context, theme, s, currentLang),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(70),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top Left: Clean Menu Button opening the slide-out drawer
                HoverPop(
                  scale: 1.12,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(21),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: IconButton(
                      key: const Key('homeMenuButton'),
                      icon: const Icon(
                        Icons.menu_rounded,
                        color: Color(0xFF1D1F1B),
                        size: 21,
                      ),
                      onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                      tooltip: 'Menu',
                    ),
                  ),
                ),

                // Top Right: Just 2 clean, spacious controls (Language + Unified Profile Pill)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Clean circular Language Switcher (Test Key: appLanguageMenuButton)
                    HoverPop(
                      scale: 1.12,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(21),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: AppLanguageMenuButton(tooltip: s.languageTooltip),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Unified Profile & Sign-Out Pill
                    Container(
                      height: 42,
                      padding: const EdgeInsets.only(left: 6, right: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(21),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: const Color(0xFF4A7C2C),
                            child: Text(
                              widget.user.displayName.isNotEmpty
                                  ? widget.user.displayName[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 112),
                            child: Text(
                              widget.user.displayName,
                              key: const Key('signedInUserName'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1D1F1B),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 1,
                            height: 18,
                            color: const Color(0xFFE5E6DF),
                          ),
                          HoverPop(
                            scale: 1.15,
                            child: IconButton(
                              key: const Key('signOutButton'),
                              tooltip: s.signOut,
                              onPressed: widget.onSignOut,
                              icon: const Icon(
                                Icons.logout_rounded,
                                color: Color(0xFF6B7062),
                                size: 18,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildHomeTab(context, colors, theme, currentLang),
          MealScreen(
            api: _api,
            pickPhoto: widget.pickPhoto,
            user: widget.user,
            mealService: widget.mealService,
            showAppBar: false,
            onPhotoScanned: (foodName, photoBytes) {
              if (photoBytes.length > 100 && mounted) {
                setState(() {
                  _sessionPhotosByFood[foodName] = photoBytes;
                });
              }
            },
            onMealLogged: (log, photoBytes) {
              if (photoBytes != null && photoBytes.length > 100 && mounted) {
                setState(() {
                  _sessionPhotosByLogId[log.id] = photoBytes;
                  _sessionPhotosByFood[log.confirmedFood] = photoBytes;
                });
              }
            },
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
      bottomNavigationBar: _buildFloatingBottomNav(s),
    );
  }

  Widget _buildNavigationDrawer(
    BuildContext context,
    ThemeData theme,
    AppStrings s,
    AppLanguage currentLang,
  ) {
    return Drawer(
      backgroundColor: const Color(0xFFF7F6F2),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF3F6F22), Color(0xFF6B9A36)],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    child: Text(
                      widget.user.displayName.isNotEmpty
                          ? widget.user.displayName[0].toUpperCase()
                          : 'U',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.user.displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.user.email,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      currentLang.displayLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _drawerNavItem(
                    icon: Icons.home_rounded,
                    label: s.navHome,
                    selected: _selectedIndex == 0,
                    onTap: () {
                      Navigator.of(context).pop();
                      setState(() => _selectedIndex = 0);
                      _refreshHomeData();
                    },
                  ),
                  _drawerNavItem(
                    icon: Icons.center_focus_strong_rounded,
                    label: s.scanAMeal,
                    selected: _selectedIndex == 1,
                    onTap: () {
                      Navigator.of(context).pop();
                      setState(() => _selectedIndex = 1);
                    },
                  ),
                  _drawerNavItem(
                    icon: Icons.restaurant_menu_rounded,
                    label: s.navHistory,
                    selected: _selectedIndex == 2,
                    onTap: () {
                      Navigator.of(context).pop();
                      setState(() => _selectedIndex = 2);
                    },
                  ),
                  _drawerNavItem(
                    icon: Icons.bar_chart_rounded,
                    label: s.navWeekly,
                    selected: _selectedIndex == 3,
                    onTap: () {
                      Navigator.of(context).pop();
                      setState(() => _selectedIndex = 3);
                    },
                  ),
                  _drawerNavItem(
                    icon: Icons.auto_awesome_outlined,
                    label: s.askAiCoach,
                    selected: _selectedIndex == 4,
                    onTap: () {
                      Navigator.of(context).pop();
                      setState(() => _selectedIndex = 4);
                    },
                  ),
                  const Divider(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text(
                      s.languageTooltip,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: const Color(0xFF767B6E),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final lang in AppLanguage.values)
                          ChoiceChip(
                            label: Text(lang.displayLabel),
                            selected: lang == currentLang,
                            onSelected: (_) {
                              context.setAppLanguage(lang);
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: const Icon(Icons.settings_ethernet_rounded),
                    title: Text(s.configureServerUrl),
                    onTap: () {
                      Navigator.of(context).pop();
                      _openServerSettings();
                    },
                  ),
                  if (widget.auth != null)
                    ListTile(
                      key: const Key('drawerChangePasswordTile'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      leading: const Icon(Icons.lock_reset_rounded),
                      title: Text(s.changePassword),
                      onTap: () {
                        Navigator.of(context).pop();
                        _openChangePasswordDialog();
                      },
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onSignOut();
                  },
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: Text(s.signOut),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerNavItem({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      selected: selected,
      selectedTileColor: const Color(0xFFE7F0DC),
      leading: Icon(
        icon,
        color: selected ? const Color(0xFF4A7C2C) : const Color(0xFF5D6158),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? const Color(0xFF284714) : const Color(0xFF1D1F1B),
        ),
      ),
      onTap: onTap,
    );
  }

  Widget _buildFloatingBottomNav(AppStrings s) {
    return Container(
      margin: const EdgeInsets.only(left: 20, right: 20, bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(40),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF23321A).withValues(alpha: 0.12),
            blurRadius: 26,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          // Tab 0: Home
          HoverPop(
            scale: 1.25,
            child: InkWell(
              onTap: () {
                setState(() => _selectedIndex = 0);
                _refreshHomeData();
              },
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _selectedIndex == 0 ? Icons.home_rounded : Icons.home_outlined,
                      color: _selectedIndex == 0 ? const Color(0xFFF2AA24) : const Color(0xFF8C9086),
                      size: 26,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.navHome,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _selectedIndex == 0 ? const Color(0xFFF2AA24) : const Color(0xFF8C9086),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Tab 2: Meal History / Plate
          HoverPop(
            scale: 1.25,
            child: InkWell(
              onTap: () => setState(() => _selectedIndex = 2),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.restaurant_menu_rounded,
                      color: _selectedIndex == 2 ? const Color(0xFF1E201B) : const Color(0xFF8C9086),
                      size: 24,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.navHistory,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _selectedIndex == 2 ? const Color(0xFF1E201B) : const Color(0xFF8C9086),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Center Scan Button with Prominent Black Circular Lens
          HoverPop(
            scale: 1.15,
            child: GestureDetector(
              onTap: () => setState(() => _selectedIndex = 1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: const BoxDecoration(
                      color: Color(0xFF171916),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.center_focus_strong_rounded,
                      color: Colors.white,
                      size: 25,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.navScan,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _selectedIndex == 1 ? const Color(0xFF1E201B) : const Color(0xFF8C9086),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Tab 4: AI Coach
          HoverPop(
            scale: 1.25,
            child: InkWell(
              onTap: () => setState(() => _selectedIndex = 4),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _selectedIndex == 4 ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded,
                      color: _selectedIndex == 4 ? const Color(0xFF4A7C2C) : const Color(0xFF8C9086),
                      size: 24,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.navCoach,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _selectedIndex == 4 ? const Color(0xFF4A7C2C) : const Color(0xFF8C9086),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Tab 3: Weekly Analytics
          HoverPop(
            scale: 1.25,
            child: InkWell(
              onTap: () => setState(() => _selectedIndex = 3),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _selectedIndex == 3 ? Icons.bar_chart_rounded : Icons.bar_chart_outlined,
                      color: _selectedIndex == 3 ? const Color(0xFF4A7C2C) : const Color(0xFF8C9086),
                      size: 25,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.navWeekly,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _selectedIndex == 3 ? const Color(0xFF4A7C2C) : const Color(0xFF8C9086),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFirstScanWelcomeCard(
    BuildContext context,
    ThemeData theme,
    AppStrings s,
  ) {
    return Container(
      key: const Key('homeEmptyScanCard'),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF223016).withValues(alpha: 0.07),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEEF7E4), Color(0xFFD9EDC2)],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF6BBF3B).withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.center_focus_strong_rounded,
              size: 38,
              color: Color(0xFF3F6F22),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Ready for Your First Scan?',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1B1D19),
              letterSpacing: -0.3,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          const Text(
            'Snap or upload a photo of any Pakistani dish to recognize it, confirm your portion, and track verified calories.',
            style: TextStyle(
              fontSize: 13.5,
              color: Color(0xFF767B6E),
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Row(
            children: const [
              Expanded(
                child: _OnboardingStepPill(
                  icon: Icons.camera_alt_outlined,
                  label: 'Snap Photo',
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _OnboardingStepPill(
                  icon: Icons.check_circle_outline_rounded,
                  label: 'Confirm Dish',
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _OnboardingStepPill(
                  icon: Icons.local_fire_department_outlined,
                  label: 'Get Calories',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: HoverPop(
              scale: 1.03,
              child: FilledButton.icon(
                key: const Key('homeEmptyScanCta'),
                onPressed: () => setState(() => _selectedIndex = 1),
                icon: const Icon(Icons.camera_alt_rounded, size: 19),
                label: const Text('Start Scanning'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF3F6F22),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab(
    BuildContext context,
    ColorScheme colors,
    ThemeData theme,
    AppLanguage currentLang,
  ) {
    final s = context.l10n;
    final todaySummary = computeTodaySummary(_recentLogs);
    final previewLogs = _recentLogs.take(3).toList();
    final MealLog? latestLog = previewLogs.isNotEmpty ? previewLogs.first : null;
    final featuredDishName = latestLog != null
        ? localizedFoodName(latestLog.confirmedFood, currentLang)
        : '';
    final featuredWeight = latestLog != null
        ? '${latestLog.portionGrams.toStringAsFixed(0)} g'
        : '';

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([_refreshHomeData(), _checkBackendHealth()]);
      },
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        children: [
          // Hero Greeting matching Mockup Screen 1
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.appTitle,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4A7C2C),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Let's Check Your",
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1B1D19),
                    letterSpacing: -0.6,
                    height: 1.15,
                  ),
                ),
                const Text(
                  "Meal Together",
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF767B6E),
                    letterSpacing: -0.6,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  s.understandYourMeal,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF8A8E83),
                  ),
                ),
              ],
            ),
          ),

          // Search Bar & Filter Button Row matching Mockup
          Row(
            children: [
              Expanded(
                child: HoverPop(
                  scale: 1.02,
                  onTap: _openFoodSearch,
                  child: Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECEBE6),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Row(
                      children: const [
                        Icon(Icons.search_rounded, color: Color(0xFF868A80), size: 22),
                        SizedBox(width: 12),
                        Text(
                          'Enter a food...',
                          style: TextStyle(
                            color: Color(0xFF868A80),
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              HoverPop(
                scale: 1.1,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFFECEBE6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.tune_rounded, color: Color(0xFF1D1F1B), size: 22),
                    onPressed: _openFoodSearch,
                    tooltip: 'Filter',
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Quick Actions: Scan Meal & Ask AI Coach
          Row(
            children: [
              Expanded(
                child: HoverPop(
                  scale: 1.04,
                  child: FilledButton.icon(
                    key: const Key('homeScanMealButton'),
                    onPressed: () => setState(() => _selectedIndex = 1),
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: Text(s.scanAMeal),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1E201B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HoverPop(
                  scale: 1.04,
                  child: OutlinedButton.icon(
                    key: const Key('homeOpenCoachButton'),
                    onPressed: () => setState(() => _selectedIndex = 4),
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18, color: Color(0xFF4A7C2C)),
                    label: Text(s.askAiCoach, style: const TextStyle(color: Color(0xFF1E201B))),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Color(0xFFD6D7D0)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          if (latestLog == null)
            _buildFirstScanWelcomeCard(context, theme, s)
          else ...[
            // "Last scans" Section Header (only shown once the user has scanned at least one meal)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Last scans',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1B1D19),
                    letterSpacing: -0.3,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedIndex = 2),
                  child: const Text(
                    'See all',
                    style: TextStyle(
                      color: Color(0xFF868B80),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Featured Showcase Plate Card displaying the user's real scanned meal & photo
            Center(
              child: HoverPop(
                scale: 1.02,
                enableShadow: true,
                onTap: () => setState(() => _selectedIndex = 2),
                child: Container(
                  width: 310,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(36),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF223016).withValues(alpha: 0.09),
                        blurRadius: 30,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildFeaturedDishPlate(
                        latestLog,
                        featuredDishName,
                        152,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        featuredDishName,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1C1E1A),
                          letterSpacing: -0.3,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        latestLog.hasCalories
                            ? '$featuredWeight · ${latestLog.calories!.toStringAsFixed(0)} kcal'
                            : featuredWeight,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF7E8377),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: HoverMacroPill(
                                icon: const Icon(
                                  Icons.local_fire_department_rounded,
                                  color: Color(0xFF6BBF3B),
                                  size: 18,
                                ),
                                label: 'Calories',
                                value: latestLog.hasCalories
                                    ? '${latestLog.calories!.toStringAsFixed(0)} kcal'
                                    : 'N/A',
                                color: const Color(0xFF6BBF3B),
                              ),
                            ),
                          ),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: HoverMacroPill(
                                icon: const Icon(
                                  Icons.scale_rounded,
                                  color: Color(0xFFF2AA24),
                                  size: 18,
                                ),
                                label: 'Portion',
                                value: featuredWeight,
                                color: const Color(0xFFF2AA24),
                              ),
                            ),
                          ),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: HoverMacroPill(
                                icon: const Icon(
                                  Icons.verified_outlined,
                                  color: Color(0xFFE25241),
                                  size: 18,
                                ),
                                label: latestLog.kcalPer100g != null
                                    ? 'Per 100g'
                                    : 'AI Match',
                                value: latestLog.kcalPer100g != null
                                    ? '${latestLog.kcalPer100g!.toStringAsFixed(0)} kcal'
                                    : '${latestLog.predictionConfidence.toStringAsFixed(0)}%',
                                color: const Color(0xFFE25241),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 18),

          // Today's Calorie Summary Card
          HoverPop(
            scale: 1.02,
            child: Card(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.todaysSummary,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${todaySummary.totalCalories.toStringAsFixed(0)} / 2000 kcal',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF4A7C2C),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 7,
                        value: (todaySummary.totalCalories / 2000).clamp(0.0, 1.0),
                        backgroundColor: const Color(0xFFECEBE6),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF5BA62C),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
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
                            value: '${todaySummary.totalCalories.toStringAsFixed(1)} kcal',
                          ),
                        ),
                        Expanded(
                          child: _HomeStat(
                            label: s.cookedWeight,
                            value: '${todaySummary.totalGrams.toStringAsFixed(0)} g',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Recent Meals Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.recentMeals,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _selectedIndex = 2),
                child: Text(s.viewAll),
              ),
            ],
          ),

          if (_loadingHome)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (previewLogs.isNotEmpty)
            for (final log in previewLogs)
              HoverPop(
                scale: 1.02,
                child: Card.outlined(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: _buildRecentMealAvatar(log, colors),
                    title: Text(
                      localizedFoodName(log.confirmedFood, currentLang),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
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
              ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _OnboardingStepPill extends StatelessWidget {
  const _OnboardingStepPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7F2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF4A7C2C)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF3B4035),
              ),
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
