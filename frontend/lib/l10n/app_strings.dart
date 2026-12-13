import 'package:flutter/material.dart';

import 'app_language.dart';

/// Complete localized UI strings for English (`en`), Urdu (`ur`), and Roman Urdu (`roman_ur`).
class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  bool get isRtl => language.isRtl;

  String _t({
    required String en,
    required String ur,
    required String romanUr,
  }) =>
      switch (language) {
        AppLanguage.en => en,
        AppLanguage.ur => ur,
        AppLanguage.romanUr => romanUr,
      };

  // --- Brand & Common ---
  String get appTitle => _t(
        en: 'Ghiza-o-Sehat',
        ur: 'غذا و صحت',
        romanUr: 'Ghiza-o-Sehat',
      );

  String get appTagline => _t(
        en: 'غذا و صحت · Pakistani Diet & Wellness Assistant',
        ur: 'پاکستانی غذا و صحت کا معاون',
        romanUr: 'Pakistani Ghiza-o-Sehat ka Assistant',
      );

  String get languageTooltip => _t(
        en: 'Change language',
        ur: 'زبان تبدیل کریں',
        romanUr: 'Zaban tabdeel karein',
      );

  String get cancel => _t(en: 'Cancel', ur: 'منسوخ کریں', romanUr: 'Cancel');
  String get retry => _t(en: 'Retry', ur: 'دوبارہ کوشش کریں', romanUr: 'Dobara koshish karein');
  String get delete => _t(en: 'Delete', ur: 'حذف کریں', romanUr: 'Delete karein');
  String get choose => _t(en: 'Choose', ur: 'منتخب کریں', romanUr: 'Chunein');
  String get clear => _t(en: 'Clear', ur: 'صاف کریں', romanUr: 'Saaf karein');
  String get send => _t(en: 'Send', ur: 'بھیجیں', romanUr: 'Bhejein');
  String get pleaseWait => _t(en: 'Please wait…', ur: 'براہ کرم انتظار کریں…', romanUr: 'Meherbani farma kar intezar karein…');
  String get signOut => _t(en: 'Sign out', ur: 'سائن آؤٹ', romanUr: 'Sign out');
  String get serverSettings => _t(en: 'Backend server settings', ur: 'بیک اینڈ سرور کی ترتیبات', romanUr: 'Backend server settings');
  String get configure => _t(en: 'Configure', ur: 'ترتیب دیں', romanUr: 'Set karein');
  String get saveChanges => _t(en: 'Save changes', ur: 'تبدیلیاں محفوظ کریں', romanUr: 'Tabdeeliyan mehfooz karein');

  // --- Navigation Tabs ---
  String get navHome => _t(en: 'Home', ur: 'ہوم', romanUr: 'Home');
  String get navScan => _t(en: 'Scan', ur: 'اسکین', romanUr: 'Scan');
  String get navHistory => _t(en: 'History', ur: 'ریکارڈ', romanUr: 'History');
  String get navWeekly => _t(en: 'Weekly', ur: 'ہفتہ وار', romanUr: 'Haftawar');
  String get navCoach => _t(en: 'Coach', ur: 'کوچ', romanUr: 'Coach');

  // --- Auth: Login & Register ---
  String get welcomeBack => _t(en: 'Welcome back', ur: 'خوش آمدید', romanUr: 'Khush aamdeed');
  String get loginSubtitle => _t(
        en: 'Sign in to recognize meals, confirm portions, and track your nutrition.',
        ur: 'کھانوں کی شناخت، مقدار کی تصدیق اور غذائیت کا ریکارڈ رکھنے کے لیے سائن ان کریں۔',
        romanUr: 'Khano ki shanakht, miqdar ki tasdeeq aur ghizaiyat track karne ke liye sign in karein.',
      );
  String get emailAddress => _t(en: 'Email address', ur: 'ای میل ایڈریس', romanUr: 'Email address');
  String get password => _t(en: 'Password', ur: 'پاس ورڈ', romanUr: 'Password');
  String get confirmPassword => _t(en: 'Confirm password', ur: 'پاس ورڈ کی تصدیق کریں', romanUr: 'Password ki tasdeeq karein');
  String get displayName => _t(en: 'Display name', ur: 'آپ کا نام', romanUr: 'Aap ka naam');
  String get displayNameHint => _t(en: 'Name', ur: 'نام', romanUr: 'Name');
  String get preferredLanguage => _t(en: 'Preferred language', ur: 'پسندیدہ زبان', romanUr: 'Pasandeeda zaban');
  String get showPassword => _t(en: 'Show password', ur: 'پاس ورڈ دکھائیں', romanUr: 'Password dikhayein');
  String get hidePassword => _t(en: 'Hide password', ur: 'پاس ورڈ چھپائیں', romanUr: 'Password chhupayein');
  String get signIn => _t(en: 'Sign in', ur: 'سائن ان کریں', romanUr: 'Sign in karein');
  String get continueWithGoogle => _t(
        en: 'Continue with Google',
        ur: 'گوگل کے ساتھ جاری رکھیں',
        romanUr: 'Google ke sath jari rakhein',
      );
  String get orDivider => _t(en: 'or', ur: 'یا', romanUr: 'ya');
  String get createAccount => _t(en: 'Create account', ur: 'اکاؤنٹ بنائیں', romanUr: 'Account banayein');
  String get createYourAccount => _t(en: 'Create your account', ur: 'اپنا اکاؤنٹ بنائیں', romanUr: 'Apna account banayein');
  String get dontHaveAccount => _t(en: "Don't have an account?", ur: 'کیا آپ کا اکاؤنٹ نہیں ہے؟', romanUr: 'Kya aap ka account nahi hai?');
  String get alreadyHaveAccount => _t(en: 'Already have an account?', ur: 'کیا آپ کا اکاؤنٹ پہلے سے موجود ہے؟', romanUr: 'Kya aap ka account pehle se hai?');
  String get minEightChars => _t(en: 'Minimum 8 characters', ur: 'کم از کم 8 حروف', romanUr: 'Kam az kam 8 huroof');
  String get enterEmailError => _t(en: 'Enter your email address.', ur: 'اپنا ای میل ایڈریس درج کریں۔', romanUr: 'Apna email address darj karein.');
  String get validEmailError => _t(en: 'Enter a valid email address.', ur: 'درست ای میل ایڈریس درج کریں۔', romanUr: 'Durust email address darj karein.');
  String get enterPasswordError => _t(en: 'Enter your password.', ur: 'اپنا پاس ورڈ درج کریں۔', romanUr: 'Apna password darj karein.');
  String get enterAPasswordError => _t(en: 'Enter a password.', ur: 'پاس ورڈ درج کریں۔', romanUr: 'Password darj karein.');
  String get passwordLengthError => _t(en: 'Password must be at least 8 characters.', ur: 'پاس ورڈ کم از کم 8 حروف کا ہونا چاہیے۔', romanUr: 'Password kam az kam 8 huroof ka hona chahiye.');
  String get confirmPasswordError => _t(en: 'Confirm your password.', ur: 'اپنے پاس ورڈ کی تصدیق کریں۔', romanUr: 'Apne password ki tasdeeq karein.');
  String get passwordsDoNotMatch => _t(en: 'Passwords do not match.', ur: 'پاس ورڈ آپس میں نہیں ملتے۔', romanUr: 'Passwords aapas mein nahi miltay.');
  String get enterDisplayNameError => _t(en: 'Enter your display name.', ur: 'اپنا نام درج کریں۔', romanUr: 'Apna naam darj karein.');
  String get displayNameTooLong => _t(en: 'Name must be 120 characters or fewer.', ur: 'نام 120 حروف یا اس سے کم ہونا چاہیے۔', romanUr: 'Naam 120 huroof ya us se kam hona chahiye.');
  String get signInFailed => _t(en: 'Sign-in failed. Please try again.', ur: 'سائن ان ناکام رہا۔ براہ کرم دوبارہ کوشش کریں۔', romanUr: 'Sign-in nakam raha. Dobara koshish karein.');
  String get registerFailed => _t(en: 'Registration failed. Please try again.', ur: 'رجسٹریشن ناکام رہی۔ براہ کرم دوبارہ کوشش کریں۔', romanUr: 'Registration nakam rahi. Dobara koshish karein.');
  String get accountCreatedConfirmEmail => _t(
        en: 'Account created! Check your email to confirm your address, then sign in.',
        ur: 'اکاؤنٹ بن گیا! تصدیق کے لیے اپنا ای میل چیک کریں، پھر سائن ان کریں۔',
        romanUr: 'Account ban gaya! Tasdeeq ke liye apna email check karein, phir sign in karein.',
      );
  String get accountCreatedSignIn => _t(
        en: 'Account created! You can now sign in.',
        ur: 'اکاؤنٹ بن گیا! اب آپ سائن ان کر سکتے ہیں۔',
        romanUr: 'Account ban gaya! Ab aap sign in kar sakte hain.',
      );
  String get forgotPassword => _t(
        en: 'Forgot password?',
        ur: 'پاس ورڈ بھول گئے؟',
        romanUr: 'Password bhool gaye?',
      );
  String get resetPasswordTitle => _t(
        en: 'Reset password',
        ur: 'پاس ورڈ ری سیٹ کریں',
        romanUr: 'Password reset karein',
      );
  String get resetPasswordSubtitle => _t(
        en: 'Enter your account email and we will send you a password reset link & code.',
        ur: 'اپنے اکاؤنٹ کا ای میل درج کریں، ہم آپ کو پاس ورڈ ری سیٹ لنک اور کوڈ بھیجیں گے۔',
        romanUr: 'Apne account ka email darj karein, hum aap ko password reset link aur code bhejein ge.',
      );
  String get sendResetEmail => _t(
        en: 'Send reset email',
        ur: 'ری سیٹ ای میل بھیجیں',
        romanUr: 'Reset email bhejein',
      );
  String get resetEmailSent => _t(
        en: 'Reset email sent! Check your inbox or Spam folder for the reset link or code.',
        ur: 'ری سیٹ ای میل بھیج دی گئی! اپنا ان باکس یا اسپیم فولڈر چیک کریں۔',
        romanUr: 'Reset email bhej di gayi! Apna inbox ya Spam folder check karein.',
      );
  String get alreadyHaveResetCode => _t(
        en: 'Already have a recovery code?',
        ur: 'کیا آپ کے پاس پہلے سے ریکوری کوڈ ہے؟',
        romanUr: 'Kya aap ke paas recovery code hai?',
      );
  String get recoveryCodeLabel => _t(
        en: 'Recovery code or reset link',
        ur: 'ریکوری کوڈ یا ری سیٹ لنک',
        romanUr: 'Recovery code ya reset link',
      );
  String get recoveryCodeHint => _t(
        en: 'Paste reset link or 6-digit code',
        ur: 'ری سیٹ لنک یا 6 ہندسوں کا کوڈ پیسٹ کریں',
        romanUr: 'Reset link ya 6-digit code paste karein',
      );
  String get recoveryCodeHelper => _t(
        en: 'If the email link opens a localhost page, copy that URL and paste it here.',
        ur: 'اگر ای میل لنک localhost کھولے تو اس کا لنک کاپی کر کے یہاں پیسٹ کریں۔',
        romanUr: 'Agar email link localhost khole to us ka URL copy kar ke yahan paste karein.',
      );
  String get enterRecoveryCodeError => _t(
        en: 'Paste the reset link or enter the recovery code from your email.',
        ur: 'اپنے ای میل سے ری سیٹ لنک پیسٹ کریں یا ریکوری کوڈ درج کریں۔',
        romanUr: 'Apne email se reset link paste karein ya recovery code darj karein.',
      );
  String get newPasswordLabel => _t(
        en: 'New password',
        ur: 'نیا پاس ورڈ',
        romanUr: 'Naya password',
      );
  String get updatePassword => _t(
        en: 'Update password',
        ur: 'پاس ورڈ اپ ڈیٹ کریں',
        romanUr: 'Password update karein',
      );
  String get passwordUpdatedSuccess => _t(
        en: 'Password updated successfully!',
        ur: 'پاس ورڈ کامیابی سے تبدیل ہو گیا!',
        romanUr: 'Password kamyabi se tabdeel ho gaya!',
      );
  String get changePassword => _t(
        en: 'Change password',
        ur: 'پاس ورڈ تبدیل کریں',
        romanUr: 'Password tabdeel karein',
      );
  String get resendEmail => _t(
        en: 'Resend email',
        ur: 'ای میل دوبارہ بھیجیں',
        romanUr: 'Email dobara bhejein',
      );
  String deviceLockedMessage(String remaining) => _t(
        en: 'Too many failed attempts on this device. Please wait $remaining before trying again.',
        ur: 'اس ڈیوائس پر بہت زیادہ ناکام کوششیں ہو چکی ہیں۔ دوبارہ کوشش سے پہلے $remaining انتظار کریں۔',
        romanUr: 'Is device par bohat zyada nakam koshishein ho chuki hain. Dobara koshish se pehle $remaining intezar karein.',
      );
  String get supabaseConfigBanner => _t(
        en: 'Pass SUPABASE_URL and SUPABASE_ANON_KEY via --dart-define when running.',
        ur: 'چلاتے وقت --dart-define کے ذریعے SUPABASE_URL اور SUPABASE_ANON_KEY فراہم کریں۔',
        romanUr: 'Run karte waqt --dart-define se SUPABASE_URL aur SUPABASE_ANON_KEY dein.',
      );

  // --- Home Tab ---
  String get understandYourMeal => _t(
        en: 'Understand your meal',
        ur: 'اپنے کھانے کو سمجھیں',
        romanUr: 'Understand your meal',
      );
  String welcomeHomeSubtitle(String name) => _t(
        en: 'Welcome back, $name. Snap or pick a food photo, confirm your dish, enter cooked grams, and log it.',
        ur: 'خوش آمدید، $name۔ کھانے کی تصویر لیں یا منتخب کریں، ڈش کی تصدیق کریں، پکے ہوئے وزن (گرام) درج کریں اور محفوظ کریں۔',
        romanUr: 'Khush aamdeed, $name. Khane ki tasveer lein ya chunein, dish ki tasdeeq karein, pakay hue grams darj karein aur save karein.',
      );
  String get scanAMeal => _t(en: 'Scan a meal', ur: 'کھانا اسکین کریں', romanUr: 'Khana scan karein');
  String get askAiCoach => _t(en: 'Ask AI Coach', ur: 'اے آئی کوچ سے پوچھیں', romanUr: 'AI Coach se poochein');
  String get checkingBackend => _t(en: 'Checking backend...', ur: 'بیک اینڈ چیک کیا جا رہا ہے...', romanUr: 'Backend check ho raha hai...');
  String backendConnected(int count) => _t(
        en: 'Backend connected · $count classes ready',
        ur: 'بیک اینڈ منسلک · $count کھانے تیار ہیں',
        romanUr: 'Backend connected · $count khane tayyar hain',
      );
  String backendOffline(String url) => _t(
        en: 'Backend offline · $url',
        ur: 'بیک اینڈ آف لائن · $url',
        romanUr: 'Backend offline · $url',
      );
  String get recheckBackend => _t(en: 'Recheck backend', ur: 'بیک اینڈ دوبارہ چیک کریں', romanUr: 'Backend dobara check karein');
  String get todaysSummary => _t(en: "Today's Summary", ur: 'آج کا خلاصہ', romanUr: 'Aaj ka Khulasa');
  String get mealsToday => _t(en: 'Meals Today', ur: 'آج کے کھانے', romanUr: 'Aaj ke Khane');
  String get verifiedCalories => _t(en: 'Verified Calories', ur: 'تصدیق شدہ کیلوریز', romanUr: 'Tasdeeq Shuda Calories');
  String get cookedWeight => _t(en: 'Cooked Weight', ur: 'پکا ہوا وزن', romanUr: 'Paka Hua Wazan');
  String get recentMeals => _t(en: 'Recent Meals', ur: 'حالیہ کھانے', romanUr: 'Haliya Khane');
  String get viewAll => _t(en: 'View all', ur: 'سب دیکھیں', romanUr: 'Sab dekhein');
  String get weeklyAnalytics => _t(en: 'Weekly analytics', ur: 'ہفتہ وار تجزیہ', romanUr: 'Haftawar tajziya');
  String get noMealsHomeEmpty => _t(
        en: 'No meals logged yet. Tap "Scan a meal" above to log your first meal.',
        ur: 'ابھی کوئی کھانا محفوظ نہیں کیا گیا۔ پہلا کھانا درج کرنے کے لیے اوپر "کھانا اسکین کریں" پر ٹیپ کریں۔',
        romanUr: 'Abhi koi khana save nahi hua. Pehla khana darj karne ke liye upar "Khana scan karein" par tap karein.',
      );
  String get caloriesUnavailable => _t(
        en: 'Calories unavailable',
        ur: 'کیلوریز دستیاب نہیں',
        romanUr: 'Calories dastiyab nahi',
      );

  // --- Scan / Meal Screen ---
  List<String> get scanSteps => _t(
        en: '1. Photo|2. Confirm|3. Portion|4. Result',
        ur: '1. تصویر|2. تصدیق|3. مقدار|4. نتیجہ',
        romanUr: '1. Tasveer|2. Tasdeeq|3. Miqdar|4. Nateeja',
      ).split('|');

  String get scanConfirmTitle => _t(
        en: 'Scan & confirm meal',
        ur: 'کھانا اسکین اور تصدیق کریں',
        romanUr: 'Khana scan aur tasdeeq karein',
      );
  String get scanInstructions => _t(
        en: 'Choose a photo, confirm the food, then enter its cooked weight in grams.',
        ur: 'تصویر منتخب کریں، کھانے کی تصدیق کریں، پھر پکا ہوا وزن گرام میں درج کریں۔',
        romanUr: 'Tasveer chunein, khane ki tasdeeq karein, phir us ka paka hua wazan grams mein darj karein.',
      );
  String get retryConnection => _t(en: 'Retry connection', ur: 'کنکشن دوبارہ چیک کریں', romanUr: 'Connection dobara check karein');
  String get configureServerUrl => _t(en: 'Configure server URL', ur: 'سرور یو آر ایل سیٹ کریں', romanUr: 'Server URL set karein');
  String get selectFoodPhoto => _t(en: 'Select food photograph', ur: 'کھانے کی تصویر منتخب کریں', romanUr: 'Khane ki tasveer chunein');
  String get takePhotoCamera => _t(en: 'Take photo with camera', ur: 'کیمرے سے تصویر لیں', romanUr: 'Camera se tasveer lein');
  String get notAFoodItemError => _t(
        en: "It's not a food item. Please change the image and upload a food photo.",
        ur: 'یہ کھانے کی چیز نہیں ہے۔ براہ کرم تصویر تبدیل کریں اور کھانے کی تصویر اپ لوڈ کریں۔',
        romanUr: 'Yeh khane ki cheez nahi hai. Meherbani kar ke tasveer tabdeel karein aur khane ki photo upload karein.',
      );
  String get unsupportedFoodItemError => _t(
        en: 'This image does not match any of the 36 Pakistani dishes the model is trained on. Please upload a clear photo of a supported Pakistani meal.',
        ur: 'یہ تصویر ان 36 پاکستانی کھانوں میں سے کسی سے میل نہیں کھاتی جن پر ماڈل کی تربیت ہوئی ہے۔ براہ کرم سپورٹڈ پاکستانی کھانے کی واضح تصویر اپ لوڈ کریں۔',
        romanUr: 'Yeh tasveer un 36 Pakistani khanon mein se kisi se match nahi karti jin par model trained hai. Meherbani kar ke supported Pakistani khane ki wazeh tasveer upload karein.',
      );
  String photoLabel(String name) => _t(en: 'Photo: $name', ur: 'تصویر: $name', romanUr: 'Tasveer: $name');
  String predictionTitle(String food) => _t(
        en: 'Prediction: $food',
        ur: 'اندازہ: $food',
        romanUr: 'Andaza: $food',
      );
  String get modelSuggestionsHint => _t(
        en: 'Model suggestions — please check them yourself.',
        ur: 'ماڈل کی تجاویز — براہ کرم خود تصدیق کریں۔',
        romanUr: 'Model ki tajaweez — meherbani farma kar khud check karein.',
      );
  String get confidenceNotCertainty => _t(
        en: 'Visual model confidence is not nutritional certainty.',
        ur: 'تصویری ماڈل کا اعتماد غذائی یقین کے برابر نہیں ہے۔',
        romanUr: 'Visual model ka confidence ghizai yaqeen nahi hota.',
      );
  String modelConfidencePercent(String pct) => _t(
        en: '$pct% model confidence',
        ur: '$pct% ماڈل اعتماد',
        romanUr: '$pct% model confidence',
      );
  String get yesThisIsRight => _t(en: 'Yes, this is right', ur: 'جی ہاں، یہ درست ہے', romanUr: 'Jee haan, yeh sahi hai');
  String get chooseAnotherFood => _t(en: 'Choose another food', ur: 'کوئی اور کھانا منتخب کریں', romanUr: 'Koi aur khana chunein');
  String get chooseOrCorrectFood => _t(en: 'Choose or correct the food', ur: 'کھانا منتخب کریں یا درست کریں', romanUr: 'Khana chunein ya durust karein');
  String get searchFoodList => _t(en: 'Search food list', ur: 'کھانوں کی فہرست میں تلاش کریں', romanUr: 'Khano ki list mein talash karein');
  String get confirmDishBeforeContinue => _t(
        en: 'Choose Butter Chicken, Chicken Tikka Masala, or another dish before confirming.',
        ur: 'تصدیق سے پہلے بٹر چکن، چکن تکہ مصالحہ یا کوئی اور ڈش منتخب کریں۔',
        romanUr: 'Tasdeeq se pehle Butter Chicken, Chicken Tikka Masala ya koi aur dish chunein.',
      );
  String get confirmFoodCheckbox => _t(
        en: 'I confirm this is the food I ate',
        ur: 'میں تصدیق کرتا/کرتی ہوں کہ یہی میرا کھانا ہے',
        romanUr: 'Main tasdeeq karta/karti hoon ke yehi mera khana hai',
      );
  String get cookedFoodWeightLabel => _t(
        en: 'Cooked food weight (grams)',
        ur: 'پکے ہوئے کھانے کا وزن (گرام)',
        romanUr: 'Pakay hue khane ka wazan (grams)',
      );
  String get weightMustComeFromYou => _t(
        en: 'Enter cooked edible weight in grams. Weight must come from you, not the photograph.',
        ur: 'پکے ہوئے قابلِ خوراک کھانے کا وزن گرام میں درج کریں۔ وزن تصویر سے نہیں بلکہ آپ کی طرف سے ہونا چاہیے۔',
        romanUr: 'Pakay hue khane ka wazan grams mein darj karein. Wazan tasveer se nahi balkay aap se hona chahiye.',
      );
  String get estimateCalories => _t(en: 'Estimate calories', ur: 'کیلوریز کا اندازہ لگائیں', romanUr: 'Calories ka andaza lagayein');
  String get enterPositiveGrams => _t(
        en: 'Enter a positive weight in grams, such as 50.',
        ur: 'گرام میں مثبت وزن درج کریں، جیسے 50۔',
        romanUr: 'Grams mein musbat wazan darj karein, jaise 50.',
      );
  String get nutritionUnavailableTitle => _t(
        en: 'Nutrition data unavailable',
        ur: 'غذائی معلومات دستیاب نہیں',
        romanUr: 'Ghizai maloomat dastiyab nahi',
      );
  String estimatedCaloriesTitle(Object calories) => _t(
        en: 'Estimated calories: $calories kcal',
        ur: 'متوقع کیلوریز: $calories کیلوریز',
        romanUr: 'Andazan calories: $calories kcal',
      );
  String kcalPer100gText(Object kcal) => _t(
        en: '$kcal kcal per 100 g',
        ur: '$kcal کیلوریز فی 100 گرام',
        romanUr: '$kcal kcal fi 100 g',
      );
  String portionReferenceText(String ctx) => _t(
        en: 'Portion reference: $ctx',
        ur: 'مقدار کا حوالہ: $ctx',
        romanUr: 'Miqdar ka hawala: $ctx',
      );
  String get calorieEstimateDisclaimer => _t(
        en: 'Estimate based on your entered weight and stated FAO/USDA assumptions; general wellness only, not medical advice.',
        ur: 'یہ اندازہ آپ کے درج کردہ وزن اور FAO/USDA مفروضات پر مبنی ہے؛ یہ صرف عمومی صحت کے لیے ہے، طبی مشورہ نہیں۔',
        romanUr: 'Yeh andaza aap ke darj kiye gaye wazan aur FAO/USDA maloomat par mabni hai; sirf aam sehat ke liye, tibbi mashwara nahi.',
      );
  String get savePhotoPrivately => _t(en: 'Save meal photo privately', ur: 'کھانے کی تصویر نجی طور پر محفوظ کریں', romanUr: 'Khane ki tasveer privately save karein');
  String get savePhotoSubtitle => _t(
        en: 'Off by default — photo is not retained unless enabled.',
        ur: 'پہلے سے بند — جب تک آپ آن نہ کریں تصویر محفوظ نہیں کی جاتی۔',
        romanUr: 'By default band — jab tak aap on na karein tasveer save nahi hoti.',
      );
  String get signInToSaveMeal => _t(en: 'Sign in to save meal', ur: 'کھانا محفوظ کرنے کے لیے سائن ان کریں', romanUr: 'Khana save karne ke liye sign in karein');
  String get savedToMealLog => _t(en: 'Saved to meal log', ur: 'کھانے کے ریکارڈ میں محفوظ ہو گیا', romanUr: 'Meal log mein save ho gaya');
  String get saveMealToLog => _t(en: 'Save meal to log', ur: 'کھانا ریکارڈ میں محفوظ کریں', romanUr: 'Khana log mein save karein');
  String get saveMealWithoutCalories => _t(en: 'Save meal without calories', ur: 'کیلوریز کے بغیر کھانا محفوظ کریں', romanUr: 'Calories ke baghair khana save karein');
  String get mealSavedSnackbar => _t(en: 'Meal saved to history!', ur: 'کھانا ریکارڈ میں محفوظ ہو گیا!', romanUr: 'Khana history mein save ho gaya!');
  String get viewHistory => _t(en: 'View History', ur: 'ریکارڈ دیکھیں', romanUr: 'History dekhein');
  String get scanAnotherMeal => _t(en: 'Scan another meal', ur: 'ایک اور کھانا اسکین کریں', romanUr: 'Ek aur khana scan karein');
  String get aiMealInsightsTitle => _t(en: 'AI Meal Insights & Swaps', ur: 'اے آئی غذائی مشورے اور صحت مند متبادل', romanUr: 'AI Meal Insights aur Sehatmand Mutabadil');
  String get explainingMeal => _t(en: 'Explaining meal...', ur: 'کھانے کی وضاحت ہو رہی ہے...', romanUr: 'Khane ki wazahat ho rahi hai...');
  String get explainMealButton => _t(en: 'Explain meal & healthier tips', ur: 'کھانے کی وضاحت اور صحت مند مشورے', romanUr: 'Khane ki wazahat aur sehatmand tips');
  String get healthierSwapsHeader => _t(en: 'Healthier swaps & pairings', ur: 'صحت مند متبادل اور جوڑ', romanUr: 'Sehatmand mutabadil aur pairings');
  String get mealHistoryTooltip => _t(en: 'Meal history', ur: 'کھانوں کا ریکارڈ', romanUr: 'Khano ki history');

  // --- Food Search & Disambiguation ---
  String get searchSelectFoodTitle => _t(en: 'Search & Select Food', ur: 'کھانا تلاش اور منتخب کریں', romanUr: 'Khana Talash aur Muntakhib Karein');
  String get searchFoodHint => _t(
        en: 'Search (e.g., chapati, roti, biryani)',
        ur: 'تلاش کریں (مثلاً چپاتی، روٹی، بریانی)',
        romanUr: 'Talash karein (jaise chapati, roti, biryani)',
      );
  String get noMatchingFoods => _t(en: 'No matching foods found.', ur: 'کوئی مماثل کھانا نہیں ملا۔', romanUr: 'Koi milta julta khana nahi mila.');
  String get verifiedKcalBadge => _t(en: 'Verified kcal', ur: 'تصدیق شدہ کیلوریز', romanUr: 'Verified kcal');
  String get specificDishConfirmation => _t(en: 'Specific Dish Confirmation', ur: 'مخصوص ڈش کی تصدیق', romanUr: 'Makhsoos Dish ki Tasdeeq');
  String confirmedCurryMessage(String dish) => _t(
        en: 'Confirmed dish: $dish (you can switch below if needed; curries currently log without calories).',
        ur: 'منتخب ڈش: $dish (ضرورت ہو تو نیچے سے تبدیل کر سکتے ہیں)۔',
        romanUr: 'Muntakhib dish: $dish (zaroorat ho to neeche se tabdeel kar sakte hain).',
      );
  String get disambiguateCurryMessage => _t(
        en: 'Butter Chicken and Chicken Tikka Masala look visually indistinguishable in photos. Select your specific dish before confirming:',
        ur: 'بٹر چکن اور چکن تکہ مصالحہ تصویر میں ایک جیسے نظر آتے ہیں۔ تصدیق سے پہلے اپنی مخصوص ڈش منتخب کریں:',
        romanUr: 'Butter Chicken aur Chicken Tikka Masala tasveer mein ek jaise lagte hain. Tasdeeq se pehle apni makhsoos dish chunein:',
      );
  String get otherSearch => _t(en: 'Other / Search', ur: 'دیگر / تلاش کریں', romanUr: 'Deegar / Talash');

  // --- History Screen ---
  String get mealHistoryTitle => _t(en: 'Meal History', ur: 'کھانوں کا ریکارڈ', romanUr: 'Khano ki History');
  String get deleteMealLogTitle => _t(en: 'Delete Meal Log', ur: 'کھانے کا ریکارڈ حذف کریں', romanUr: 'Meal Log Delete Karein');
  String deleteMealLogConfirm(String food) => _t(
        en: 'Are you sure you want to delete this $food log?',
        ur: 'کیا آپ واقعی $food کا یہ ریکارڈ حذف کرنا چاہتے ہیں؟',
        romanUr: 'Kya aap waqai $food ka yeh log delete karna chahte hain?',
      );
  String get mealDeleted => _t(en: 'Meal deleted', ur: 'کھانا حذف کر دیا گیا', romanUr: 'Khana delete kar diya gaya');
  String get mealLogUpdated => _t(en: 'Meal log updated', ur: 'کھانے کا ریکارڈ اپڈیٹ ہو گیا', romanUr: 'Meal log update ho gaya');
  String get emptyHistoryText => _t(
        en: 'No meals logged yet.\nConfirm a meal on the scan tab to save it here.',
        ur: 'ابھی کوئی کھانا محفوظ نہیں کیا گیا۔\nیہاں محفوظ کرنے کے لیے اسکین ٹیب پر کھانے کی تصدیق کریں۔',
        romanUr: 'Abhi koi khana save nahi hua.\nYahan save karne ke liye Scan tab par khane ki tasdeeq karein.',
      );
  String get scanFirstMeal => _t(en: 'Scan your first meal', ur: 'اپنا پہلا کھانا اسکین کریں', romanUr: 'Apna pehla khana scan karein');
  String filterAll(int count) => _t(en: 'All ($count)', ur: 'سب ($count)', romanUr: 'Sab ($count)');
  String get filterLast7Days => _t(en: 'Last 7 days', ur: 'گزشتہ 7 دن', romanUr: 'Pichle 7 din');
  String get filterWithCalories => _t(en: 'With calories', ur: 'کیلوریز کے ساتھ', romanUr: 'Calories ke sath');
  String get noMealsMatchFilter => _t(en: 'No meals match this filter.', ur: 'اس فلٹر کے مطابق کوئی کھانا نہیں ملا۔', romanUr: 'Is filter ke mutabiq koi khana nahi mila.');
  String get today => _t(en: 'Today', ur: 'آج', romanUr: 'Aaj');
  String get yesterday => _t(en: 'Yesterday', ur: 'کل', romanUr: 'Kal');
  String get editMealTooltip => _t(en: 'Edit or correct meal', ur: 'کھانے میں ترمیم کریں', romanUr: 'Khana edit ya durust karein');
  String get deleteMealTooltip => _t(en: 'Delete meal log', ur: 'ریکارڈ حذف کریں', romanUr: 'Meal log delete karein');
  String get editMealDialogTitle => _t(en: 'Edit Meal Log', ur: 'کھانے کے ریکارڈ میں ترمیم', romanUr: 'Meal Log Edit Karein');
  String get confirmedFoodLabel => _t(en: 'Confirmed food', ur: 'تصدیق شدہ کھانا', romanUr: 'Tasdeeq shuda khana');
  String get cookedWeightGrams => _t(en: 'Cooked weight (grams)', ur: 'پکا ہوا وزن (گرام)', romanUr: 'Paka hua wazan (grams)');
  String get enterPositiveWeightShort => _t(en: 'Enter a positive weight in grams.', ur: 'گرام میں مثبت وزن درج کریں۔', romanUr: 'Grams mein musbat wazan darj karein.');
  String dayMealsSummary(int count, String kcal) => _t(
        en: '$count meal${count == 1 ? '' : 's'} · $kcal kcal',
        ur: '$count کھانے · $kcal کیلوریز',
        romanUr: '$count khane · $kcal kcal',
      );

  // --- Weekly Summary Screen ---
  String get weeklyAnalyticsTitle => _t(en: 'Weekly Analytics', ur: 'ہفتہ وار تجزیہ', romanUr: 'Haftawar Tajziya');
  String get prev7Days => _t(en: 'Previous 7 days', ur: 'پچھلے 7 دن', romanUr: 'Pichle 7 din');
  String get next7Days => _t(en: 'Next 7 days', ur: 'اگلے 7 دن', romanUr: 'Agle 7 din');
  String get last7DaysTitle => _t(en: 'Last 7 Days', ur: 'گزشتہ 7 دن', romanUr: 'Pichle 7 Din');
  String get sevenDayWindow => _t(en: '7-Day Window', ur: '7 دن کا دورانیہ', romanUr: '7 Din ka Dauraniya');
  String get noMealsInWindow => _t(
        en: 'No meals logged in this 7-day window.',
        ur: 'ان 7 دنوں میں کوئی کھانا محفوظ نہیں کیا گیا۔',
        romanUr: 'In 7 dinon mein koi khana save nahi hua.',
      );
  String get loggedMealsKpi => _t(en: 'Logged Meals', ur: 'محفوظ کھانے', romanUr: 'Save Khane');
  String verifiedUnestimatedSubtitle(int est, int unest) => _t(
        en: '$est verified · $unest unestimated',
        ur: '$est تصدیق شدہ · $unest غیر متوقع',
        romanUr: '$est tasdeeq shuda · $unest baghair andaza',
      );
  String get weeklyCaloriesKpi => _t(en: 'Weekly Calories', ur: 'ہفتہ وار کیلوریز', romanUr: 'Haftawar Calories');
  String get verifiedMealsOnly => _t(en: 'Verified meals only', ur: 'صرف تصدیق شدہ کھانے', romanUr: 'Sirf tasdeeq shuda khane');
  String get dailyAverageKpi => _t(en: 'Daily Average', ur: 'روزانہ اوسط', romanUr: 'Rozana Ausat');
  String rangeSubtitle(String min, String max) => _t(
        en: 'Range: $min–$max kcal',
        ur: 'حد: $min–$max کیلوریز',
        romanUr: 'Had: $min–$max kcal',
      );
  String get noVerifiedCalorieDays => _t(en: 'No verified calorie days', ur: 'کوئی تصدیق شدہ دن نہیں', romanUr: 'Koi tasdeeq shuda din nahi');
  String get foodVarietyKpi => _t(en: 'Food Variety', ur: 'کھانوں کا تنوع', romanUr: 'Khano ki Variety');
  String dishCountValue(int count) => _t(
        en: '$count ${count == 1 ? 'dish' : 'dishes'}',
        ur: '$count کھانے',
        romanUr: '$count ${count == 1 ? 'dish' : 'dishes'}',
      );
  String gramsLoggedSubtitle(String grams) => _t(
        en: '$grams g logged',
        ur: '$grams گرام محفوظ',
        romanUr: '$grams g save',
      );
  String get dailyVerifiedCalories => _t(en: 'Daily Verified Calories', ur: 'روزانہ تصدیق شدہ کیلوریز', romanUr: 'Rozana Tasdeeq Shuda Calories');
  String get mostFrequentFoods => _t(en: 'Most Frequent Foods', ur: 'سب سے زیادہ کھائے جانے والے کھانے', romanUr: 'Sab se Zyada Khaye Gaye Khane');
  String get aiWeeklyInsights => _t(en: 'AI Weekly Insights', ur: 'اے آئی ہفتہ وار جائزہ', romanUr: 'AI Haftawar Jaiza');
  String get aiWeeklySubtitle => _t(
        en: 'Narrates the deterministic weekly stats above in your chosen language.',
        ur: 'اوپر دیے گئے ہفتہ وار اعداد و شمار کو آپ کی منتخب زبان میں بیان کرتا ہے۔',
        romanUr: 'Upar diye gaye haftawar stats ko aap ki pasandeeda zaban mein bayan karta hai.',
      );
  String get generatingWeeklyInsights => _t(en: 'Generating weekly insights...', ur: 'ہفتہ وار جائزہ تیار ہو رہا ہے...', romanUr: 'Haftawar jaiza tayyar ho raha hai...');
  String get narrateWeeklyStats => _t(en: 'Narrate my weekly stats', ur: 'میرا ہفتہ وار جائزہ بتائیں', romanUr: 'Mera haftawar jaiza batayein');
  String get refreshWeeklyInsights => _t(en: 'Refresh weekly insights', ur: 'ہفتہ وار جائزہ تازہ کریں', romanUr: 'Haftawar jaiza taza karein');
  String get deterministicSummaryNote => _t(
        en: 'Deterministic summary computed directly from your saved meal logs using verified FAO Pakistan & USDA nutrition data.',
        ur: 'یہ خلاصہ آپ کے محفوظ کھانوں سے FAO پاکستان اور USDA کے تصدیق شدہ ڈیٹا کے مطابق براہ راست حساب کیا گیا ہے۔',
        romanUr: 'Yeh khulasa aap ke saved meal logs se FAO Pakistan aur USDA ke tasdeeq shuda data ke mutabiq seedha calculate kiya gaya hai.',
      );

  // --- Chat / Coach Screen ---
  String get wellnessCoachTitle => _t(en: 'Pakistani Wellness Coach', ur: 'پاکستانی صحت اور غذائی کوچ', romanUr: 'Pakistani Sehat aur Ghizai Coach');
  String get wellnessCoachAppBar => _t(en: 'Wellness Coach', ur: 'صحت کوچ', romanUr: 'Wellness Coach');
  String recentMealsChip(int count) => _t(
        en: 'Recent meals ($count)',
        ur: 'حالیہ کھانے ($count)',
        romanUr: 'Haliya khane ($count)',
      );
  String get chatDisclaimerBanner => _t(
        en: 'General nutrition guidance only — calorie figures come from the verified meal estimator, not AI.',
        ur: 'صرف عمومی غذائی رہنمائی — کیلوریز تصدیق شدہ غذائی نظام سے آتی ہیں، اے آئی سے نہیں۔',
        romanUr: 'Sirf aam ghizai rehnumai — calories tasdeeq shuda meal estimator se aati hain, AI se nahi.',
      );
  String get chatEmptyHeading => _t(
        en: 'Ask about everyday Pakistani meals',
        ur: 'روزمرہ پاکستانی کھانوں کے بارے میں پوچھیں',
        romanUr: 'Rozmarra Pakistani khano ke baare mein poochein',
      );
  String get chatEmptySubtitle => _t(
        en: 'Tap a suggested question below or type your own.',
        ur: 'نیچے دیے گئے کسی سوال پر ٹیپ کریں یا اپنا سوال لکھیں۔',
        romanUr: 'Neeche diye gaye sawal par tap karein ya apna sawal likhein.',
      );
  String get coachThinking => _t(en: 'Coach is thinking...', ur: 'کوچ سوچ رہا ہے...', romanUr: 'Coach soch raha hai...');
  String get chatInputHint => _t(
        en: 'Ask a nutrition question...',
        ur: 'غذائیت سے متعلق سوال پوچھیں...',
        romanUr: 'Ghizaiyat ka koi sawal poochein...',
      );

  // --- Server Settings Dialog ---
  String get serverSettingsTitle => _t(en: 'Backend Server Settings', ur: 'بیک اینڈ سرور کی ترتیبات', romanUr: 'Backend Server Settings');
  String get serverSettingsDesc => _t(
        en: 'Choose how your phone connects to the FastAPI inference backend:',
        ur: 'منتخب کریں کہ آپ کا فون FastAPI بیک اینڈ سے کیسے منسلک ہو:',
        romanUr: 'Chunein ke aap ka phone FastAPI backend se kaise connect ho:',
      );
  String get autoDetect => _t(en: 'Auto-detect', ur: 'خودکار تلاش', romanUr: 'Auto-detect');
  String get backendApiUrl => _t(en: 'Backend API URL', ur: 'بیک اینڈ API یو آر ایل', romanUr: 'Backend API URL');
  String get testConnection => _t(en: 'Test connection', ur: 'کنکشن چیک کریں', romanUr: 'Connection check karein');
  String get testingConnection => _t(en: 'Testing connection...', ur: 'کنکشن چیک ہو رہا ہے...', romanUr: 'Connection check ho raha hai...');
  String get saveAndReconnect => _t(en: 'Save & Reconnect', ur: 'محفوظ کریں اور منسلک ہوں', romanUr: 'Save aur Reconnect karein');
  String get enterServerUrlError => _t(en: 'Enter a backend server URL.', ur: 'بیک اینڈ سرور یو آر ایل درج کریں۔', romanUr: 'Backend server URL darj karein.');

  // --- Short Day Names ---
  String shortDayName(int weekday) {
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const ur = ['پیر', 'منگل', 'بدھ', 'جمعرات', 'جمعہ', 'ہفتہ', 'اتوار'];
    const roman = ['Pir', 'Mangal', 'Budh', 'Jumerat', 'Juma', 'Hafta', 'Itwar'];
    final idx = (weekday - 1).clamp(0, 6);
    return switch (language) {
      AppLanguage.en => en[idx],
      AppLanguage.ur => ur[idx],
      AppLanguage.romanUr => roman[idx],
    };
  }
}

/// Convenience accessors on [BuildContext].
extension AppLocalizationContext on BuildContext {
  AppLanguage get appLanguage => AppLanguageScope.languageOf(this);
  AppStrings get l10n => AppStrings(appLanguage);
  void setAppLanguage(AppLanguage language) {
    AppLanguageScope.maybeOf(this)?.setLanguage(language);
  }
}
