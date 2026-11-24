import 'package:flutter/material.dart';

/// Supported application languages for Ghiza-o-Sehat.
enum AppLanguage {
  en('en', 'English', false),
  ur('ur', 'اردو', true),
  romanUr('roman_ur', 'Roman Urdu', false);

  const AppLanguage(this.code, this.displayLabel, this.isRtl);

  final String code;
  final String displayLabel;
  final bool isRtl;

  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;

  static AppLanguage fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return switch (normalized) {
      'ur' => AppLanguage.ur,
      'roman_ur' => AppLanguage.romanUr,
      _ => AppLanguage.en,
    };
  }
}

/// App-wide language state controller.
class AppLanguageController extends ChangeNotifier {
  AppLanguageController({
    AppLanguage initialLanguage = AppLanguage.en,
    this.onLanguageChanged,
  }) : _language = initialLanguage;

  AppLanguage _language;
  final void Function(AppLanguage language)? onLanguageChanged;

  AppLanguage get language => _language;

  void setLanguage(AppLanguage next, {bool notifyCallback = true}) {
    if (_language == next) return;
    _language = next;
    notifyListeners();
    if (notifyCallback) {
      onLanguageChanged?.call(next);
    }
  }

  void setLanguageCode(String? code, {bool notifyCallback = true}) {
    setLanguage(
      AppLanguage.fromCode(code),
      notifyCallback: notifyCallback,
    );
  }
}

/// Exposes [AppLanguageController] throughout the widget tree.
class AppLanguageScope extends InheritedNotifier<AppLanguageController> {
  const AppLanguageScope({
    super.key,
    required AppLanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppLanguageController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
        ?.notifier;
  }

  static AppLanguage languageOf(BuildContext context) {
    return maybeOf(context)?.language ?? AppLanguage.en;
  }
}

/// Compact reusable language switcher widget for AppBars or auth screens.
class AppLanguageMenuButton extends StatelessWidget {
  const AppLanguageMenuButton({
    super.key,
    this.tooltip,
  });

  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final controller = AppLanguageScope.maybeOf(context);
    final current = controller?.language ?? AppLanguage.en;
    return PopupMenuButton<AppLanguage>(
      key: const Key('appLanguageMenuButton'),
      tooltip: tooltip ?? 'Language',
      icon: const Icon(Icons.translate),
      initialValue: current,
      onSelected: (lang) => controller?.setLanguage(lang),
      itemBuilder: (context) => [
        for (final lang in AppLanguage.values)
          PopupMenuItem<AppLanguage>(
            key: Key('appLanguageOption_${lang.code}'),
            value: lang,
            child: Row(
              children: [
                Icon(
                  lang == current
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: lang == current
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                const SizedBox(width: 10),
                Text(lang.displayLabel),
              ],
            ),
          ),
      ],
    );
  }
}

/// Inline segmented chips for switching language (used on Login / Register).
class AppLanguageSwitcherChips extends StatelessWidget {
  const AppLanguageSwitcherChips({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppLanguageScope.maybeOf(context);
    final current = controller?.language ?? AppLanguage.en;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final lang in AppLanguage.values)
          ChoiceChip(
            key: Key('authLangChip_${lang.code}'),
            label: Text(lang.displayLabel),
            selected: current == lang,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => controller?.setLanguage(lang),
          ),
      ],
    );
  }
}
