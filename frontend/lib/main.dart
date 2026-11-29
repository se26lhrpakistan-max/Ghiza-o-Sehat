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
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'services/meal_service.dart';

export 'screens/scan_meal_screen.dart' show MealScreen;
export 'screens/splash_screen.dart' show SplashScreen;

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
  runApp(MainApp(auth: auth, mealService: mealService, showSplash: true));
}

class MainApp extends StatefulWidget {
  const MainApp({
    super.key,
    this.api,
    this.pickPhoto,
    this.auth,
    this.mealService,
    this.initialLanguage,
    this.showSplash = false,
  });

  final ApiService? api;
  final Future<XFile?> Function()? pickPhoto;
  final AuthService? auth;
  final MealService? mealService;
  final AppLanguage? initialLanguage;
  final bool showSplash;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  late final AppLanguageController _languageController = AppLanguageController(
    initialLanguage: widget.initialLanguage ??
        AppLanguage.fromCode(widget.auth?.currentUser?.preferredLanguage),
  );
  late bool _splashFinished = !widget.showSplash;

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
            theme: ThemeData(
              colorSchemeSeed: const Color(0xFF4A7C2C),
              scaffoldBackgroundColor: const Color(0xFFF7F6F2),
              useMaterial3: true,
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFFF7F6F2),
                elevation: 0,
                scrolledUnderElevation: 0,
              ),
              cardTheme: CardThemeData(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
            builder: (context, child) => Directionality(
              textDirection: lang.textDirection,
              child: child ?? const SizedBox.shrink(),
            ),
            home: !_splashFinished
                ? SplashScreen(
                    onFinished: () {
                      if (mounted) setState(() => _splashFinished = true);
                    },
                  )
                : widget.auth != null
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
  StreamSubscription<bool>? _recoverySub;
  AppUser? _user;
  bool _showRegister = false;
  bool _recoveryDialogOpen = false;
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
    _recoverySub = widget.auth.passwordRecoveryEvents.listen((_) {
      if (mounted && !_recoveryDialogOpen) {
        _openSetNewPasswordDialog();
      }
    });
  }

  Future<void> _openSetNewPasswordDialog() async {
    _recoveryDialogOpen = true;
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
        barrierDismissible: false,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            final s = ctx.l10n;
            return AlertDialog(
              title: Text(s.resetPasswordTitle),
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
                      controller: passCtrl,
                      enabled: !busy,
                      obscureText: obscureNew,
                      decoration: InputDecoration(
                        labelText: s.newPasswordLabel,
                        helperText: s.minEightChars,
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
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
                      controller: confirmCtrl,
                      enabled: !busy,
                      obscureText: obscureConfirm,
                      decoration: InputDecoration(
                        labelText: s.confirmPassword,
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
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
                            await widget.auth.updatePassword(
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
      _recoveryDialogOpen = false;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _recoverySub?.cancel();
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
        auth: widget.auth,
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
