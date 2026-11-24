import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../api_service.dart';
import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../services/meal_service.dart';
import '../utils/food_labels.dart';
import '../widgets/curry_disambiguation_card.dart';
import '../widgets/food_search_dialog.dart';
import '../widgets/portion_helper.dart';
import '../widgets/server_settings_dialog.dart';
import 'meal_history_screen.dart';

class MealScreen extends StatefulWidget {
  const MealScreen({
    super.key,
    this.api,
    this.pickPhoto,
    this.user,
    this.onSignOut,
    this.mealService,
    this.showAppBar = true,
    this.onMealSaved,
    this.onViewHistory,
    this.onClassesLoaded,
  });

  final ApiService? api;
  final Future<XFile?> Function()? pickPhoto;
  final AppUser? user;
  final Future<void> Function()? onSignOut;
  final MealService? mealService;
  final bool showAppBar;
  final VoidCallback? onMealSaved;
  final VoidCallback? onViewHistory;
  final ValueChanged<List<String>>? onClassesLoaded;

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  late final ApiService _api = widget.api ?? ApiService();
  late final MealService _mealService = _resolveMealService();
  final _weight = TextEditingController();
  final _scrollController = ScrollController();
  final _resultKey = GlobalKey();

  List<String> _classes = [];
  Map<String, dynamic>? _prediction;
  Map<String, dynamic>? _result;
  String? _food;
  String? _error;
  String? _photoName;
  Uint8List? _photoBytes;
  String? _photoMimeType;
  String? _selectedPortionContext;
  bool _cameFromCreamyCurry = false;
  bool _confirmed = false;
  bool _busy = false;
  bool _saved = false;
  bool _savePhotoThumbnail = false;
  MealExplanation? _explanation;
  bool _explaining = false;
  String? _explainError;
  late String _explainLanguage = normalizeAiLanguage(
    widget.user?.preferredLanguage,
  );
  AppLanguage? _lastObservedAppLanguage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appLang = AppLanguageScope.languageOf(context);
    if (_lastObservedAppLanguage != appLang) {
      _lastObservedAppLanguage = appLang;
      _explainLanguage = appLang.code;
    }
  }

  MealService _resolveMealService() {
    if (widget.mealService != null) return widget.mealService!;
    if (widget.user != null) {
      try {
        sb.Supabase.instance.client;
        return SupabaseMealService();
      } catch (_) {
        return MockMealService();
      }
    }
    return MockMealService();
  }

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  bool get _canConfirmFood =>
      _food != null && !isCreamyCurryVisualClass(_food!);

  int get _activeStep {
    if (_saved || _result != null) return 3;
    if (_confirmed && _canConfirmFood) return 2;
    if (_prediction != null) return 1;
    return 0;
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        final message = switch (error) {
          ApiException e => e.message,
          MealServiceException e => e.message,
          _ => 'Something went wrong. Please try again.',
        };
        setState(() => _error = message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadClasses() => _run(() async {
        final foods = await _api.classes();
        if (foods.isEmpty) {
          throw ApiException('No foods were returned. Please retry.');
        }
        if (mounted) {
          setState(() => _classes = foods);
          widget.onClassesLoaded?.call(foods);
        }
      });

  String? _detectImageMimeType(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes.take(8).join(',') == '137,80,78,71,13,10,26,10') {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
        ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }

  Future<void> _selectPhoto({ImageSource source = ImageSource.gallery}) =>
      _run(() async {
        final photo = await (widget.pickPhoto?.call() ??
            ImagePicker().pickImage(
              source: source,
              maxWidth: 1280,
              maxHeight: 1280,
              imageQuality: 85,
            ));
        if (photo == null || !mounted) return;
        final bytes = await photo.readAsBytes();
        setState(() {
          _photoName = photo.name;
          _photoBytes = bytes;
          _photoMimeType = _detectImageMimeType(bytes);
          _prediction = null;
          _result = null;
          _food = null;
          _cameFromCreamyCurry = false;
          _confirmed = false;
          _saved = false;
          _savePhotoThumbnail = false;
          _explanation = null;
          _explainError = null;
          _explaining = false;
          _selectedPortionContext = null;
          _weight.clear();
        });
        final prediction = await _api.predict(photo);
        if (!mounted) return;
        setState(() {
          _prediction = prediction;
          final predictedFood = prediction['prediction'] as String;
          _food = _classes.contains(predictedFood) ? predictedFood : null;
          _cameFromCreamyCurry =
              predictedFood == 'creamy_chicken_curry' ||
              _food == 'creamy_chicken_curry';
          _confirmed = false;
          _saved = false;
          _savePhotoThumbnail = false;
          _explanation = null;
          _explainError = null;
        });
      });

  void _changeFood(String? food) => setState(() {
        _food = food;
        _cameFromCreamyCurry = food == 'creamy_chicken_curry';
        _confirmed = false;
        _result = null;
        _error = null;
        _saved = false;
        _explanation = null;
        _explainError = null;
        _explaining = false;
        _selectedPortionContext = null;
      });

  void _selectDisambiguatedCurry(String dish) => setState(() {
        _food = dish;
        _cameFromCreamyCurry = true;
        _confirmed = false;
        _result = null;
        _error = null;
        _saved = false;
        _explanation = null;
        _explainError = null;
        _explaining = false;
        _selectedPortionContext = null;
      });

  Future<void> _openFoodSearch() async {
    if (_busy || _classes.isEmpty) return;
    final selected = await FoodSearchDialog.show(
      context,
      classes: _classes,
      selected: _food,
    );
    if (selected != null && mounted) {
      _changeFood(selected);
    }
  }

  Future<void> _openServerSettings() async {
    final updated = await ServerSettingsDialog.show(context, api: _api);
    if (updated == true && mounted) {
      await _loadClasses();
    }
  }

  Future<void> _estimate() async {
    final grams = double.tryParse(_weight.text.trim());
    if (grams == null || !grams.isFinite || grams <= 0) {
      setState(() => _error = context.l10n.enterPositiveGrams);
      return;
    }
    if (!_confirmed || !_canConfirmFood) return;
    await _run(() async {
      setState(() {
        _result = null;
        _saved = false;
        _explanation = null;
        _explainError = null;
        _explaining = false;
      });
      final result = await _api.estimate(_food!, grams);
      if (mounted) {
        setState(() => _result = result);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _resultKey.currentContext;
          if (ctx != null) {
            Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      }
    });
  }

  Future<void> _saveMeal() async {
    if (_result == null || _food == null || widget.user == null) return;
    final grams = double.tryParse(_weight.text.trim());
    if (grams == null || !grams.isFinite || grams <= 0) return;

    final isEstimated = _result!['status'] == 'estimated';
    await _run(() async {
      await _mealService.saveMeal(
        userId: widget.user!.id,
        confirmedFood: _food!,
        portionGrams: grams,
        calories: isEstimated ? (_result!['calories'] as num).toDouble() : null,
        nutritionStatus: isEstimated ? 'estimated' : 'unavailable',
        kcalPer100g: isEstimated
            ? (_result!['kcal_per_100g'] as num?)?.toDouble()
            : null,
        sourceName: isEstimated ? _result!['source_name'] as String? : null,
        sourceReference:
            isEstimated ? _result!['source_reference'] as String? : null,
        predictedClass: _prediction?['prediction'] as String?,
        predictionConfidence:
            (_prediction?['confidence'] as num?)?.toDouble(),
        top3: _prediction?['top3'] as List<dynamic>?,
        preparationContext: _selectedPortionContext != null
            ? {'portion_label': _selectedPortionContext}
            : const {},
        imageBytes: (_savePhotoThumbnail &&
                _photoBytes != null &&
                _photoBytes!.length > 100 &&
                _photoMimeType != null)
            ? _photoBytes
            : null,
        imageMimeType: _savePhotoThumbnail ? _photoMimeType : null,
      );
      if (mounted) {
        setState(() => _saved = true);
        widget.onMealSaved?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.mealSavedSnackbar),
            action: widget.onViewHistory != null
                ? SnackBarAction(
                    label: context.l10n.viewHistory,
                    onPressed: widget.onViewHistory!,
                  )
                : null,
          ),
        );
      }
    });
  }

  void _resetMeal() {
    setState(() {
      _photoName = null;
      _photoBytes = null;
      _photoMimeType = null;
      _prediction = null;
      _result = null;
      _food = null;
      _cameFromCreamyCurry = false;
      _confirmed = false;
      _saved = false;
      _savePhotoThumbnail = false;
      _explanation = null;
      _explainError = null;
      _explaining = false;
      _error = null;
      _selectedPortionContext = null;
      _weight.clear();
    });
  }

  @override
  void dispose() {
    _weight.dispose();
    _scrollController.dispose();
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _explainMeal() async {
    if (_result == null || _food == null || _explaining) return;
    final isEstimated = _result!['status'] == 'estimated';
    final portionGrams =
        (_result!['portion_grams'] as num?)?.toDouble() ??
        double.tryParse(_weight.text.trim()) ??
        0.0;
    if (portionGrams <= 0) return;

    setState(() {
      _explaining = true;
      _explainError = null;
    });

    try {
      final explanation = await _api.explainMeal(
        food: (_result!['confirmed_food'] as String?) ?? _food!,
        portionGrams: portionGrams,
        estimatedCalories:
            isEstimated ? (_result!['calories'] as num?)?.toDouble() : null,
        kcalPer100g:
            isEstimated ? (_result!['kcal_per_100g'] as num?)?.toDouble() : null,
        nutritionStatus: isEstimated ? 'estimated' : 'unavailable',
        source: isEstimated ? _result!['source_name'] as String? : null,
        portionContext: _selectedPortionContext,
        language: _explainLanguage,
      );
      if (!mounted) return;
      setState(() => _explanation = explanation);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _explainError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _explainError =
            'Could not generate meal insights right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _explaining = false);
      }
    }
  }

  Widget _buildSavePhotoSwitch(BuildContext context) {
    if (widget.user == null ||
        _photoBytes == null ||
        _photoBytes!.length <= 100 ||
        _photoMimeType == null) {
      return const SizedBox.shrink();
    }
    final s = context.l10n;
    return SwitchListTile(
      key: const Key('savePhotoToggle'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(s.savePhotoPrivately),
      subtitle: Text(s.savePhotoSubtitle),
      value: _savePhotoThumbnail,
      onChanged: _busy || _saved
          ? null
          : (value) => setState(() => _savePhotoThumbnail = value),
    );
  }

  Widget _buildMealExplanationSection(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final explanation = _explanation;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome, color: colors.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                s.aiMealInsightsTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final entry in kAiLanguageLabels.entries)
              ChoiceChip(
                key: Key('mealLangChip_${entry.key}'),
                label: Text(entry.value),
                selected: _explainLanguage == entry.key,
                onSelected: _explaining
                    ? null
                    : (_) => setState(() => _explainLanguage = entry.key),
              ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.tonalIcon(
          key: const Key('explainMealButton'),
          onPressed: _explaining ? null : _explainMeal,
          icon: _explaining
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.tips_and_updates_outlined),
          label: Text(
            _explaining ? s.explainingMeal : s.explainMealButton,
          ),
        ),
        if (_explainError != null) ...[
          const SizedBox(height: 8),
          Text(
            _explainError!,
            style: TextStyle(color: colors.error, fontSize: 13),
          ),
        ],
        if (explanation != null) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('mealExplanationCard'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Directionality(
              textDirection: explanation.language == 'ur'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    explanation.summary,
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (explanation.healthierAlternatives.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      s.healthierSwapsHeader,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final tip in explanation.healthierAlternatives)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text('• $tip'),
                      ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    explanation.portionTip,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    explanation.disclaimer,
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
    );
  }

  String _label(BuildContext context, String food) {
    final lang = context.appLanguage;
    if (lang == AppLanguage.ur) {
      final ur = foodUrduName(food);
      if (ur.isNotEmpty) return ur;
    }
    return formatFoodLabel(food);
  }

  Widget _buildStepIndicator(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final labels = context.l10n.scanSteps;
    final current = _activeStep;

    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              decoration: BoxDecoration(
                color: i < current
                    ? colors.primaryContainer
                    : i == current
                        ? colors.primary
                        : colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                labels[i],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: i < current
                          ? colors.onPrimaryContainer
                          : i == current
                              ? colors.onPrimary
                              : colors.onSurfaceVariant,
                    ),
              ),
            ),
          ),
          if (i < labels.length - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final dropdownItems = <String>[
      ..._classes,
      if (_food != null && !_classes.contains(_food)) _food!,
    ];

    final content = SafeArea(
      child: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.all(20),
        children: [
          _buildStepIndicator(context),
          const SizedBox(height: 16),
          Text(
            widget.showAppBar ? s.understandYourMeal : s.scanConfirmTitle,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(s.scanInstructions),
          const SizedBox(height: 16),
          if (_busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 6),
            Text(s.pleaseWait),
            const SizedBox(height: 12),
          ],
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.errorContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _error!,
                key: const Key('error'),
                style: TextStyle(color: colors.error),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_classes.isEmpty) ...[
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Backend URL: ${_api.baseUrl}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: _busy ? null : _loadClasses,
                          child: Text(s.retryConnection),
                        ),
                        TextButton.icon(
                          key: const Key('configureServerButton'),
                          onPressed: _busy ? null : _openServerSettings,
                          icon: const Icon(Icons.settings_ethernet, size: 18),
                          label: Text(s.configureServerUrl),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('selectPhoto'),
                  onPressed: _busy || _classes.isEmpty
                      ? null
                      : () => _selectPhoto(source: ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(s.selectFoodPhoto),
                ),
              ),
              if (widget.pickPhoto == null) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  key: const Key('takePhotoCamera'),
                  tooltip: s.takePhotoCamera,
                  onPressed: _busy || _classes.isEmpty
                      ? null
                      : () => _selectPhoto(source: ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                ),
              ],
            ],
          ),
          if (_photoName != null) ...[
            const SizedBox(height: 8),
            Text(s.photoLabel(_photoName!)),
          ],
          if (_photoBytes != null && _photoBytes!.length > 100) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                _photoBytes!,
                height: 190,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ],
          if (_prediction != null) ...[
            const SizedBox(height: 20),
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.predictionTitle(
                              _label(context, _prediction!['prediction'] as String),
                            ),
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        if (_prediction!['confidence'] is num)
                          Chip(
                            label: Text(
                              '${(_prediction!['confidence'] as num).toStringAsFixed(1)}%',
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(s.modelSuggestionsHint),
                    const SizedBox(height: 2),
                    Text(
                      s.confidenceNotCertainty,
                      key: const Key('confidenceNotCertaintyNote'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final candidate in _prediction!['top3'] as List)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(_label(context, candidate['class'] as String)),
                        subtitle: Text(
                          s.modelConfidencePercent(
                            (candidate['confidence'] as num).toStringAsFixed(1),
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: _busy
                              ? null
                              : () => _changeFood(candidate['class'] as String),
                          child: Text(s.choose),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          key: const Key('confirmYesButton'),
                          onPressed: _busy || !_canConfirmFood
                              ? null
                              : () => setState(() {
                                    _confirmed = true;
                                    _result = null;
                                    _error = null;
                                    _saved = false;
                                  }),
                          icon: const Icon(Icons.check_circle_outline, size: 18),
                          label: Text(s.yesThisIsRight),
                        ),
                        OutlinedButton.icon(
                          key: const Key('chooseAnotherFoodButton'),
                          onPressed: _busy ? null : _openFoodSearch,
                          icon: const Icon(Icons.search, size: 18),
                          label: Text(s.chooseAnotherFood),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(_food),
                    initialValue: _food != null && dropdownItems.contains(_food)
                        ? _food
                        : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: s.chooseOrCorrectFood,
                    ),
                    items: dropdownItems
                        .map(
                          (food) => DropdownMenuItem(
                            value: food,
                            child: Text(_label(context, food)),
                          ),
                        )
                        .toList(),
                    onChanged: _busy ? null : _changeFood,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: s.searchFoodList,
                  icon: const Icon(Icons.search),
                  onPressed: _busy || _classes.isEmpty ? null : _openFoodSearch,
                ),
              ],
            ),
            if (_food == 'creamy_chicken_curry' || _cameFromCreamyCurry)
              CurryDisambiguationCard(
                selectedDish: (_food == 'butter_chicken' ||
                        _food == 'chicken_tikka_masala')
                    ? _food
                    : null,
                onSelectDish: _selectDisambiguatedCurry,
                onSearchOther: _openFoodSearch,
              ),
            if (_food == 'creamy_chicken_curry')
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  s.confirmDishBeforeContinue,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.confirmFoodCheckbox),
              value: _confirmed,
              onChanged: _busy || !_canConfirmFood
                  ? null
                  : (value) => setState(() {
                      _confirmed = value ?? false;
                      _result = null;
                      _saved = false;
                      _explanation = null;
                      _explainError = null;
                    }),
            ),
            if (_confirmed && _canConfirmFood)
              PortionGuideWidget(
                food: _food!,
                currentGrams: double.tryParse(_weight.text),
                selectedContext: _selectedPortionContext,
                onSelectGrams: (grams) {
                  setState(() {
                    _weight.text = grams.toStringAsFixed(0);
                    _result = null;
                    _error = null;
                    _saved = false;
                    _explanation = null;
                    _explainError = null;
                  });
                },
                onSelectContext: (contextLabel) {
                  setState(() => _selectedPortionContext = contextLabel);
                },
              ),
            TextField(
              controller: _weight,
              enabled: !_busy && _confirmed && _canConfirmFood,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.cookedFoodWeightLabel,
                hintText: '50',
              ),
              onChanged: (_) => setState(() {
                _result = null;
                _error = null;
                _saved = false;
                _explanation = null;
                _explainError = null;
              }),
            ),
            const SizedBox(height: 8),
            Text(s.weightMustComeFromYou),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy || !_confirmed || !_canConfirmFood
                  ? null
                  : _estimate,
              child: Text(s.estimateCalories),
            ),
          ],
          if (_result != null) ...[
            const SizedBox(height: 20),
            Container(
              key: _resultKey,
              child: Card(
                color: _result!['status'] == 'unavailable'
                    ? colors.surfaceContainerHigh
                    : colors.primaryContainer.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_result!['status'] == 'unavailable') ...[
                        Text(
                          s.nutritionUnavailableTitle,
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(_result!['reason'] as String),
                        const SizedBox(height: 12),
                        _buildSavePhotoSwitch(context),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const Key('saveMealButton'),
                          onPressed: _busy || _saved || widget.user == null
                              ? null
                              : _saveMeal,
                          icon: Icon(
                            _saved ? Icons.check : Icons.bookmark_add_outlined,
                          ),
                          label: Text(
                            widget.user == null
                                ? s.signInToSaveMeal
                                : _saved
                                    ? s.savedToMealLog
                                    : s.saveMealWithoutCalories,
                          ),
                        ),
                      ] else ...[
                        Text(
                          s.estimatedCaloriesTitle(_result!['calories']),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_label(context, _result!['confirmed_food'] as String)} · ${_result!['portion_grams']} g',
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(s.kcalPer100gText(_result!['kcal_per_100g'])),
                        if (_selectedPortionContext != null)
                          Text(s.portionReferenceText(_selectedPortionContext!)),
                        const SizedBox(height: 8),
                        Text(
                          _result!['source_name'] as String,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        SelectableText(_result!['source_reference'] as String),
                        for (final note in _result!['notes'] as List)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(note as String),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          s.calorieEstimateDisclaimer,
                          key: const Key('calorieEstimateDisclaimer'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildSavePhotoSwitch(context),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const Key('saveMealButton'),
                          onPressed: _busy || _saved || widget.user == null
                              ? null
                              : _saveMeal,
                          icon: Icon(
                            _saved ? Icons.check : Icons.bookmark_add_outlined,
                          ),
                          label: Text(
                            widget.user == null
                                ? s.signInToSaveMeal
                                : _saved
                                    ? s.savedToMealLog
                                    : s.saveMealToLog,
                          ),
                        ),
                      ],
                      const Divider(height: 24),
                      _buildMealExplanationSection(context),
                      if (_saved) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          key: const Key('scanAnotherMealButton'),
                          onPressed: _resetMeal,
                          icon: const Icon(Icons.refresh),
                          label: Text(s.scanAnotherMeal),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (!widget.showAppBar) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [
          AppLanguageMenuButton(tooltip: s.languageTooltip),
          IconButton(
            tooltip: s.serverSettings,
            icon: const Icon(Icons.settings_ethernet),
            onPressed: _busy ? null : _openServerSettings,
          ),
          if (widget.user != null) ...[
            IconButton(
              key: const Key('mealHistoryButton'),
              tooltip: s.mealHistoryTooltip,
              icon: const Icon(Icons.history),
              onPressed: () {
                if (widget.onViewHistory != null) {
                  widget.onViewHistory!();
                  return;
                }
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MealHistoryScreen(
                      mealService: _mealService,
                      userId: widget.user!.id,
                      api: _api,
                      availableClasses: _classes,
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: Text(
                  widget.user!.displayName,
                  key: const Key('signedInUserName'),
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ),
          ],
          if (widget.onSignOut != null)
            IconButton(
              key: const Key('signOutButton'),
              tooltip: s.signOut,
              onPressed: _busy ? null : widget.onSignOut,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: content,
    );
  }
}
