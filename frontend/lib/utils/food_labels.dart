import '../l10n/app_language.dart';

/// Shared Pakistani dish metadata, English/Urdu labels, and search matching.
class FoodMetadata {
  const FoodMetadata({
    required this.canonicalName,
    required this.englishName,
    required this.urduName,
    required this.category,
    this.aliases = const [],
    this.hasVerifiedNutrition = false,
  });

  final String canonicalName;
  final String englishName;
  final String urduName;
  final String category;
  final List<String> aliases;
  final bool hasVerifiedNutrition;
}

const Map<String, FoodMetadata> kFoodCatalog = {
  // --- All 36 Model V2 Pakistani dishes (backed by FAO Pakistan 2001 / USDA FDC) ---
  'aloo_gobi': FoodMetadata(
    canonicalName: 'aloo_gobi',
    englishName: 'Aloo Gobi',
    urduName: 'آلو گوبھی',
    category: 'rice_curry',
    aliases: ['potato cauliflower', 'sabzi', 'gobhi'],
    hasVerifiedNutrition: true,
  ),
  'aloo_gosht': FoodMetadata(
    canonicalName: 'aloo_gosht',
    englishName: 'Aloo Gosht',
    urduName: 'آلو گوشت',
    category: 'rice_curry',
    aliases: ['potato meat curry', 'salan', 'gosht'],
    hasVerifiedNutrition: true,
  ),
  'bhindi': FoodMetadata(
    canonicalName: 'bhindi',
    englishName: 'Bhindi Masala',
    urduName: 'بھنڈی',
    category: 'rice_curry',
    aliases: ['okra', 'ladyfinger', 'bhindi masala'],
    hasVerifiedNutrition: true,
  ),
  'biryani': FoodMetadata(
    canonicalName: 'biryani',
    englishName: 'Biryani',
    urduName: 'بریانی',
    category: 'rice_curry',
    aliases: ['chicken biryani', 'mutton biryani', 'rice', 'chawal'],
    hasVerifiedNutrition: true,
  ),
  'chai_tea': FoodMetadata(
    canonicalName: 'chai_tea',
    englishName: 'Pakistani Chai',
    urduName: 'چائے',
    category: 'drink',
    aliases: ['chai', 'tea', 'doodh patti', 'milk tea'],
    hasVerifiedNutrition: true,
  ),
  'chana_chaat': FoodMetadata(
    canonicalName: 'chana_chaat',
    englishName: 'Chana Chaat',
    urduName: 'چنا چاٹ',
    category: 'snack',
    aliases: ['chaat', 'chickpea salad'],
    hasVerifiedNutrition: true,
  ),
  'chana_masala': FoodMetadata(
    canonicalName: 'chana_masala',
    englishName: 'Chana Masala',
    urduName: 'چنا مصالحہ',
    category: 'rice_curry',
    aliases: ['cholay', 'chole', 'chickpeas'],
    hasVerifiedNutrition: true,
  ),
  'chapati': FoodMetadata(
    canonicalName: 'chapati',
    englishName: 'Chapati',
    urduName: 'چپاتی',
    category: 'flatbread',
    aliases: ['roti', 'phulka', 'wheat bread', 'atta roti'],
    hasVerifiedNutrition: true,
  ),
  'chapli_kebab': FoodMetadata(
    canonicalName: 'chapli_kebab',
    englishName: 'Chapli Kebab',
    urduName: 'چپلی کباب',
    category: 'meat_kebab',
    aliases: ['chapal kabab', 'peshawari kebab'],
    hasVerifiedNutrition: true,
  ),
  'chicken_roast': FoodMetadata(
    canonicalName: 'chicken_roast',
    englishName: 'Chicken Roast',
    urduName: 'چکن روسٹ',
    category: 'meat_kebab',
    aliases: ['roast chicken', 'chargha', 'steam roast'],
    hasVerifiedNutrition: true,
  ),
  'chicken_tikka': FoodMetadata(
    canonicalName: 'chicken_tikka',
    englishName: 'Chicken Tikka',
    urduName: 'چکن تکہ',
    category: 'meat_kebab',
    aliases: ['tikka', 'bbq chicken', 'grilled chicken'],
    hasVerifiedNutrition: true,
  ),
  'dal_tadka': FoodMetadata(
    canonicalName: 'dal_tadka',
    englishName: 'Dal Tadka',
    urduName: 'دال تڑکا',
    category: 'dal',
    aliases: ['daal tadka', 'daal', 'lentils', 'tarka', 'masoor dal'],
    hasVerifiedNutrition: true,
  ),
  'fish': FoodMetadata(
    canonicalName: 'fish',
    englishName: 'Fried Fish',
    urduName: 'تلی ہوئی مچھلی',
    category: 'meat_kebab',
    aliases: ['machli', 'lahori fish', 'fried fish'],
    hasVerifiedNutrition: true,
  ),
  'gajar_ka_halwa': FoodMetadata(
    canonicalName: 'gajar_ka_halwa',
    englishName: 'Gajar Ka Halwa',
    urduName: 'گاجر کا حلوہ',
    category: 'dessert',
    aliases: ['carrot halwa', 'halwa', 'gajar halwa'],
    hasVerifiedNutrition: true,
  ),
  'gulab_jamun': FoodMetadata(
    canonicalName: 'gulab_jamun',
    englishName: 'Gulab Jamun',
    urduName: 'گلاب جامن',
    category: 'dessert',
    aliases: ['mithai', 'sweet'],
    hasVerifiedNutrition: true,
  ),
  'haleem': FoodMetadata(
    canonicalName: 'haleem',
    englishName: 'Haleem',
    urduName: 'حلیم',
    category: 'dal',
    aliases: ['daleem', 'khichra'],
    hasVerifiedNutrition: true,
  ),
  'halwa_puri': FoodMetadata(
    canonicalName: 'halwa_puri',
    englishName: 'Halwa Puri',
    urduName: 'حلوہ پوری',
    category: 'breakfast',
    aliases: ['puri halwa', 'nashta'],
    hasVerifiedNutrition: true,
  ),
  'jalebi': FoodMetadata(
    canonicalName: 'jalebi',
    englishName: 'Jalebi',
    urduName: 'جلیبی',
    category: 'dessert',
    aliases: ['mithai', 'sweet'],
    hasVerifiedNutrition: true,
  ),
  'kadhi_pakora': FoodMetadata(
    canonicalName: 'kadhi_pakora',
    englishName: 'Kadhi Pakora',
    urduName: 'کڑھی پکوڑا',
    category: 'rice_curry',
    aliases: ['karhi', 'kadhi pakoda'],
    hasVerifiedNutrition: true,
  ),
  'karahi': FoodMetadata(
    canonicalName: 'karahi',
    englishName: 'Karahi',
    urduName: 'کڑاہی',
    category: 'rice_curry',
    aliases: ['chicken karahi', 'mutton karahi', 'beef karahi'],
    hasVerifiedNutrition: true,
  ),
  'keema': FoodMetadata(
    canonicalName: 'keema',
    englishName: 'Keema',
    urduName: 'قیمہ',
    category: 'rice_curry',
    aliases: ['qeema', 'minced meat'],
    hasVerifiedNutrition: true,
  ),
  'kofta': FoodMetadata(
    canonicalName: 'kofta',
    englishName: 'Kofta',
    urduName: 'کوفتہ',
    category: 'meat_kebab',
    aliases: ['meatballs', 'koftay', 'kofta curry'],
    hasVerifiedNutrition: true,
  ),
  'korma': FoodMetadata(
    canonicalName: 'korma',
    englishName: 'Korma',
    urduName: 'قورمہ',
    category: 'rice_curry',
    aliases: ['qorma', 'chicken korma', 'mutton korma'],
    hasVerifiedNutrition: true,
  ),
  'kunna': FoodMetadata(
    canonicalName: 'kunna',
    englishName: 'Kunna',
    urduName: 'کنہ',
    category: 'rice_curry',
    aliases: ['chinioti kunna', 'mutton kunna'],
    hasVerifiedNutrition: true,
  ),
  'malai_boti': FoodMetadata(
    canonicalName: 'malai_boti',
    englishName: 'Malai Boti',
    urduName: 'ملائی بوٹی',
    category: 'meat_kebab',
    aliases: ['chicken malai boti', 'bbq'],
    hasVerifiedNutrition: true,
  ),
  'mixed_sabzi': FoodMetadata(
    canonicalName: 'mixed_sabzi',
    englishName: 'Mixed Sabzi',
    urduName: 'مکس سبزی',
    category: 'rice_curry',
    aliases: ['mix vegetable', 'sabzi'],
    hasVerifiedNutrition: true,
  ),
  'naan': FoodMetadata(
    canonicalName: 'naan',
    englishName: 'Naan',
    urduName: 'نان',
    category: 'flatbread',
    aliases: ['tandoori naan', 'garlic naan', 'rogni naan'],
    hasVerifiedNutrition: true,
  ),
  'nihari': FoodMetadata(
    canonicalName: 'nihari',
    englishName: 'Nihari',
    urduName: 'نہاری',
    category: 'rice_curry',
    aliases: ['beef nihari', 'nalli nihari'],
    hasVerifiedNutrition: true,
  ),
  'pakode': FoodMetadata(
    canonicalName: 'pakode',
    englishName: 'Pakode',
    urduName: 'پکوڑے',
    category: 'snack',
    aliases: ['pakora', 'pakoda', 'fritters'],
    hasVerifiedNutrition: true,
  ),
  'paratha': FoodMetadata(
    canonicalName: 'paratha',
    englishName: 'Paratha',
    urduName: 'پراٹھا',
    category: 'flatbread',
    aliases: ['laccha paratha', 'nashta'],
    hasVerifiedNutrition: true,
  ),
  'paye': FoodMetadata(
    canonicalName: 'paye',
    englishName: 'Paye',
    urduName: 'پائے',
    category: 'rice_curry',
    aliases: ['paya', 'siri paye', 'trotters'],
    hasVerifiedNutrition: true,
  ),
  'ras_malai': FoodMetadata(
    canonicalName: 'ras_malai',
    englishName: 'Ras Malai',
    urduName: 'رس ملائی',
    category: 'dessert',
    aliases: ['rasmalai', 'dessert'],
    hasVerifiedNutrition: true,
  ),
  'saag': FoodMetadata(
    canonicalName: 'saag',
    englishName: 'Sarson ka Saag',
    urduName: 'ساگ',
    category: 'rice_curry',
    aliases: ['sarson saag', 'palak saag', 'greens'],
    hasVerifiedNutrition: true,
  ),
  'samosa': FoodMetadata(
    canonicalName: 'samosa',
    englishName: 'Samosa',
    urduName: 'سموسہ',
    category: 'snack',
    aliases: ['aloo samosa', 'keema samosa'],
    hasVerifiedNutrition: true,
  ),
  'seekh_kebab': FoodMetadata(
    canonicalName: 'seekh_kebab',
    englishName: 'Seekh Kebab',
    urduName: 'سیخ کباب',
    category: 'meat_kebab',
    aliases: ['seekh kabab', 'bbq kebab'],
    hasVerifiedNutrition: true,
  ),
  'sheermal': FoodMetadata(
    canonicalName: 'sheermal',
    englishName: 'Sheermal',
    urduName: 'شیرمال',
    category: 'flatbread',
    aliases: ['shirmal', 'taftan'],
    hasVerifiedNutrition: true,
  ),
  // --- Legacy V1 / Disambiguation aliases retained for historical meal logs ---
  'aloo_matar': FoodMetadata(
    canonicalName: 'aloo_matar',
    englishName: 'Aloo Matar',
    urduName: 'آلو مٹر',
    category: 'rice_curry',
    aliases: ['potato peas', 'matar'],
  ),
  'bhindi_masala': FoodMetadata(
    canonicalName: 'bhindi_masala',
    englishName: 'Bhindi Masala',
    urduName: 'بھنڈی مصالحہ',
    category: 'rice_curry',
    aliases: ['okra', 'ladyfinger', 'bhindi'],
    hasVerifiedNutrition: true,
  ),
  'creamy_chicken_curry': FoodMetadata(
    canonicalName: 'creamy_chicken_curry',
    englishName: 'Creamy Chicken Curry',
    urduName: 'ملائی چکن سالن',
    category: 'rice_curry',
    aliases: ['butter chicken', 'chicken tikka masala', 'salan', 'curry'],
  ),
  'butter_chicken': FoodMetadata(
    canonicalName: 'butter_chicken',
    englishName: 'Butter Chicken',
    urduName: 'بٹر چکن',
    category: 'rice_curry',
    aliases: ['murgh makhani'],
  ),
  'chicken_tikka_masala': FoodMetadata(
    canonicalName: 'chicken_tikka_masala',
    englishName: 'Chicken Tikka Masala',
    urduName: 'چکن تکہ مصالحہ',
    category: 'rice_curry',
    aliases: ['tikka masala curry'],
  ),
  'dal_makhani': FoodMetadata(
    canonicalName: 'dal_makhani',
    englishName: 'Dal Makhani',
    urduName: 'دال مکھنی',
    category: 'dal',
    aliases: ['daal makhani', 'black lentils'],
  ),
  'sheer_korma': FoodMetadata(
    canonicalName: 'sheer_korma',
    englishName: 'Sheer Korma',
    urduName: 'شیر خورمہ',
    category: 'dessert',
    aliases: ['sheer khurma', 'seviyan', 'vermicelli'],
  ),
};

String formatFoodLabel(String food) => food.replaceAll('_', ' ');

String formatFoodTitle(String food) {
  final meta = kFoodCatalog[food];
  if (meta != null) return meta.englishName;
  return food
      .split('_')
      .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

String foodUrduName(String food) => kFoodCatalog[food]?.urduName ?? '';

/// Returns Urdu script name in Urdu mode (when available), or English/Roman title otherwise.
String localizedFoodName(String food, AppLanguage language) {
  if (language == AppLanguage.ur) {
    final ur = foodUrduName(food);
    if (ur.isNotEmpty) return ur;
  }
  return formatFoodTitle(food);
}

String foodCategory(String food) => kFoodCatalog[food]?.category ?? 'other';

bool hasVerifiedNutrition(String food) =>
    kFoodCatalog[food]?.hasVerifiedNutrition ?? (food == 'chapati');

bool isCreamyCurryVisualClass(String food) => food == 'creamy_chicken_curry';

bool matchesFoodQuery(String food, String rawQuery) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) return true;
  if (food.toLowerCase().contains(query)) return true;
  if (formatFoodLabel(food).toLowerCase().contains(query)) return true;

  final meta = kFoodCatalog[food];
  if (meta == null) return false;
  if (meta.englishName.toLowerCase().contains(query)) return true;
  if (meta.urduName.toLowerCase().contains(query)) return true;
  return meta.aliases.any((alias) => alias.toLowerCase().contains(query));
}
