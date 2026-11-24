import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'api_service.dart';
import 'l10n/app_language.dart';
import 'l10n/app_strings.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/scan_meal_screen.dart';
import 'services/auth_service.dart';
import 'services/meal_service.dart';

export 'screens/scan_meal_screen.dart' show MealScreen;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AuthService auth = const UnconfiguredAuthService();
  MealService? mealService;
  if (AuthService.defaultSupabaseUrl.isNotEmpty &&
      AuthService.defaultSupabaseAnonKey.isNotEmpty) {
    await sb.Supabase.initialize(
      url: AuthService.defaultSupabaseUrl,
      publishableKey: AuthService.defaultSupabaseAnonKey,
    );
    auth = SupabaseAuthService();
    mealService = SupabaseMealService();
  }
  runApp(MainApp(auth: auth, mealService: mealService));
}

class MainApp extends StatefulWidget {
  const MainApp({
    super.key,
    this.api,
    this.pickPhoto,
    this.auth,
    this.mealService,
    this.initialLanguage,
  });

  final ApiService? api;
  final Future<XFile?> Function()? pickPhoto;
  final AuthService? auth;
  final MealService? mealService;
  final AppLanguage? initialLanguage;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  late final AppLanguageController _languageController = AppLanguageController(
    initialLanguage: widget.initialLanguage ??
        AppLanguage.fromCode(widget.auth?.currentUser?.preferredLanguage),
  );

  @override
  void dispose() {
    _languageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppLanguageScope(
      controller: _languageController,
      child: AnimatedBuilder(
        animation: _languageController,
        builder: (context, _) {
          final lang = _languageController.language;
          final strings = AppStrings(lang);
          return MaterialApp(
            title: strings.appTitle,
            debugShowCheckedModeBanner: false,
            theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
            builder: (context, child) => Directionality(
              textDirection: lang.textDirection,
              child: child ?? const SizedBox.shrink(),
            ),
            home: widget.auth != null
                ? AuthGate(
                    auth: widget.auth!,
                    api: widget.api,
                    pickPhoto: widget.pickPhoto,
                    mealService: widget.mealService,
                  )
                : MealScreen(
                    api: widget.api,
                    pickPhoto: widget.pickPhoto,
                    mealService: widget.mealService,
                  ),
          );
        },
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.auth,
    this.api,
    this.pickPhoto,
    this.mealService,
  });

  final AuthService auth;
  final ApiService? api;
  final Future<XFile?> Function()? pickPhoto;
  final MealService? mealService;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AppUser?>? _sub;
  AppUser? _user;
  bool _showRegister = false;
  String? _infoMessage;

  void _syncUserLanguage(AppUser? user) {
    if (user == null) return;
    final controller = AppLanguageScope.maybeOf(context);
    if (controller != null) {
      controller.setLanguageCode(user.preferredLanguage, notifyCallback: false);
    }
  }

  @override
  void initState() {
    super.initState();
    _user = widget.auth.currentUser;
    _sub = widget.auth.authStateChanges.listen((user) {
      if (mounted) {
        setState(() => _user = user);
        _syncUserLanguage(user);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    if (mounted) {
      setState(() {
        _user = null;
        _showRegister = false;
        _infoMessage = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    if (_user != null) {
      final resolvedMealService = widget.mealService ??
          (widget.auth is SupabaseAuthService
              ? SupabaseMealService()
              : MockMealService());
      return HomeScreen(
        api: widget.api,
        pickPhoto: widget.pickPhoto,
        user: _user!,
        onSignOut: _signOut,
        mealService: resolvedMealService,
      );
    }
    if (_showRegister) {
      return RegisterScreen(
        auth: widget.auth,
        onRegistered: (outcome) {
          setState(() {
            if (outcome.user != null) {
              _user = outcome.user;
              _showRegister = false;
              _infoMessage = null;
              _syncUserLanguage(outcome.user);
            } else {
              _showRegister = false;
              _infoMessage = outcome.requiresEmailConfirmation
                  ? s.accountCreatedConfirmEmail
                  : s.accountCreatedSignIn;
            }
          });
        },
        onSignInTap: () => setState(() {
          _showRegister = false;
          _infoMessage = null;
        }),
      );
    }
    return LoginScreen(
      auth: widget.auth,
      infoMessage: _infoMessage,
      onSignedIn: (user) {
        setState(() {
          _user = user;
          _infoMessage = null;
        });
        _syncUserLanguage(user);
      },
      onCreateAccountTap: () => setState(() {
        _showRegister = true;
        _infoMessage = null;
      }),
    );
  }
}
