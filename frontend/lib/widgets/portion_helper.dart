import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

class PortionOption {
  const PortionOption({
    required this.label,
    required this.grams,
    String? contextLabel,
  }) : contextLabel = contextLabel ?? label;

  final String label;
  final double grams;
  final String contextLabel;
}

class PortionGuideWidget extends StatelessWidget {
  const PortionGuideWidget({
    super.key,
    required this.food,
    required this.onSelectGrams,
    this.onSelectContext,
    this.selectedContext,
    this.currentGrams,
  });

  final String food;
  final ValueChanged<double> onSelectGrams;
  final ValueChanged<String>? onSelectContext;
  final String? selectedContext;
  final double? currentGrams;

  List<PortionOption> _getOptionsForFood(String food, AppLanguage lang) {
    String pick(String en, String ur, String roman) => switch (lang) {
          AppLanguage.en => en,
          AppLanguage.ur => ur,
          AppLanguage.romanUr => roman,
        };

    switch (food) {
      case 'chapati':
        return [
          PortionOption(label: pick('Small (~40g)', 'چھوٹی (~40 گرام)', 'Choti (~40g)'), grams: 40),
          PortionOption(label: pick('Medium (~50g)', 'درمیانی (~50 گرام)', 'Darmiyani (~50g)'), grams: 50),
          PortionOption(label: pick('Large (~60g)', 'بڑی (~60 گرام)', 'Bari (~60g)'), grams: 60),
          PortionOption(label: pick('2 Chapatis (~100g)', '2 چپاتیاں (~100 گرام)', '2 Chapatiyan (~100g)'), grams: 100),
        ];
      case 'naan':
        return [
          PortionOption(label: pick('Half Naan (~60g)', 'آدھا نان (~60 گرام)', 'Aadha Naan (~60g)'), grams: 60),
          PortionOption(label: pick('Small Naan (~80g)', 'چھوٹا نان (~80 گرام)', 'Chota Naan (~80g)'), grams: 80),
          PortionOption(label: pick('Medium Naan (~120g)', 'درمیانہ نان (~120 گرام)', 'Darmiyana Naan (~120g)'), grams: 120),
          PortionOption(label: pick('Large Naan (~160g)', 'بڑا نان (~160 گرام)', 'Bara Naan (~160g)'), grams: 160),
        ];
      case 'paratha':
      case 'sheermal':
        return [
          PortionOption(label: pick('Half (~60g)', 'آدھا (~60 گرام)', 'Aadha (~60g)'), grams: 60),
          PortionOption(label: pick('Small (~80g)', 'چھوٹا (~80 گرام)', 'Chota (~80g)'), grams: 80),
          PortionOption(label: pick('Medium (~120g)', 'درمیانہ (~120 گرام)', 'Darmiyana (~120g)'), grams: 120),
          PortionOption(label: pick('Large (~160g)', 'بڑا (~160 گرام)', 'Bara (~160g)'), grams: 160),
        ];
      case 'chai_tea':
        return [
          PortionOption(label: pick('Half Cup (~120g)', 'آدھا کپ (~120 گرام)', 'Aadha Cup (~120g)'), grams: 120),
          PortionOption(label: pick('1 Cup (~200g)', '1 کپ (~200 گرام)', '1 Cup (~200g)'), grams: 200),
          PortionOption(label: pick('Large Mug (~250g)', 'بڑا مگ (~250 گرام)', 'Bara Mug (~250g)'), grams: 250),
        ];
      case 'samosa':
      case 'pakode':
      case 'chana_chaat':
        return [
          PortionOption(label: pick('Small (~60g)', 'کم (~60 گرام)', 'Kam (~60g)'), grams: 60),
          PortionOption(label: pick('Standard (~100g)', 'معمول (~100 گرام)', 'Standard (~100g)'), grams: 100),
          PortionOption(label: pick('Plate (~180g)', 'پلیٹ (~180 گرام)', 'Plate (~180g)'), grams: 180),
        ];
      case 'biryani':
      case 'aloo_gobi':
      case 'aloo_gosht':
      case 'aloo_matar':
      case 'bhindi':
      case 'bhindi_masala':
      case 'chana_masala':
      case 'karahi':
      case 'korma':
      case 'nihari':
      case 'paye':
      case 'kunna':
      case 'keema':
      case 'kadhi_pakora':
      case 'saag':
      case 'mixed_sabzi':
      case 'halwa_puri':
      case 'creamy_chicken_curry':
      case 'butter_chicken':
      case 'chicken_tikka_masala':
        return [
          PortionOption(label: pick('Small Bowl (~150g)', 'چھوٹا پیالہ (~150 گرام)', 'Chota Piyala (~150g)'), grams: 150),
          PortionOption(label: pick('Plate (~250g)', 'پلیٹ (~250 گرام)', 'Plate (~250g)'), grams: 250),
          PortionOption(label: pick('Large Portion (~350g)', 'بڑی مقدار (~350 گرام)', 'Bari Miqdar (~350g)'), grams: 350),
        ];
      case 'dal_makhani':
      case 'dal_tadka':
      case 'haleem':
        return [
          PortionOption(label: pick('Small Cup (~120g)', 'چھوٹا کپ (~120 گرام)', 'Chota Cup (~120g)'), grams: 120),
          PortionOption(label: pick('Standard Bowl (~180g)', 'درمیانہ پیالہ (~180 گرام)', 'Darmiyana Piyala (~180g)'), grams: 180),
          PortionOption(label: pick('Large Bowl (~250g)', 'بڑا پیالہ (~250 گرام)', 'Bara Piyala (~250g)'), grams: 250),
        ];
      case 'chicken_tikka':
      case 'chicken_roast':
      case 'malai_boti':
      case 'seekh_kebab':
      case 'chapli_kebab':
      case 'kofta':
      case 'fish':
        return [
          PortionOption(label: pick('2 Pieces (~80g)', '2 ٹکڑے (~80 گرام)', '2 Pieces (~80g)'), grams: 80),
          PortionOption(label: pick('3-4 Pieces (~120g)', '3-4 ٹکڑے (~120 گرام)', '3-4 Pieces (~120g)'), grams: 120),
          PortionOption(label: pick('Full Serving (~180g)', 'مکمل سرونگ (~180 گرام)', 'Full Serving (~180g)'), grams: 180),
        ];
      case 'jalebi':
      case 'gulab_jamun':
      case 'ras_malai':
      case 'gajar_ka_halwa':
      case 'sheer_korma':
        return [
          PortionOption(label: pick('1 Piece (~40g)', '1 ٹکڑا (~40 گرام)', '1 Piece (~40g)'), grams: 40),
          PortionOption(label: pick('2 Pieces (~80g)', '2 ٹکڑے (~80 گرام)', '2 Pieces (~80g)'), grams: 80),
          PortionOption(label: pick('Standard Serving (~120g)', 'معمول کی مقدار (~120 گرام)', 'Standard Serving (~120g)'), grams: 120),
        ];
      default:
        return [
          PortionOption(label: pick('Light (~50g)', 'ہلکا (~50 گرام)', 'Halka (~50g)'), grams: 50),
          PortionOption(label: pick('Moderate (~100g)', 'درمیانہ (~100 گرام)', 'Darmiyana (~100g)'), grams: 100),
          PortionOption(label: pick('Standard (~150g)', 'معمول (~150 گرام)', 'Standard (~150g)'), grams: 150),
          PortionOption(label: pick('Hearty (~250g)', 'زیادہ (~250 گرام)', 'Zyada (~250g)'), grams: 250),
        ];
    }
  }

  String _getHelperText(AppLanguage lang) => switch (lang) {
        AppLanguage.ur =>
          'مقدار کا رہنما (قابلِ ترمیم حوالہ — نیچے اپنا اصل پکا ہوا وزن گرام میں درج کریں):',
        AppLanguage.romanUr =>
          'Miqdar ka guide (sirf hawale ke liye — neeche apna asal paka hua wazan grams mein darj karein):',
        AppLanguage.en =>
          'Reference portion guide (editable reference only — enter your actual cooked grams below):',
      };

  @override
  Widget build(BuildContext context) {
    final lang = context.appLanguage;
    final options = _getOptionsForFood(food, lang);
    final helper = _getHelperText(lang);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text(
          helper,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey.shade700,
              ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: options.map((opt) {
            final isSelected = selectedContext != null
                ? selectedContext == opt.contextLabel &&
                    currentGrams == opt.grams
                : currentGrams == opt.grams;
            return ChoiceChip(
              label: Text(opt.label),
              selected: isSelected,
              onSelected: (_) {
                onSelectGrams(opt.grams);
                onSelectContext?.call(opt.contextLabel);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}
