import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'package:quick_actions/quick_actions.dart';
import 'main_navigation_screen.dart';
import 'login_page.dart';
import 'profile_page.dart';
import 'language_selection_page.dart';
import 'package:easy_budget/l10n/app_localizations.dart';

import 'transaction_provider.dart';
import 'settings_provider.dart';
import 'gamification_provider.dart';
import 'report_provider.dart';
import 'scanner.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  try {
    await FirebaseAppCheck.instance
        .activate(
          providerWeb: ReCaptchaEnterpriseProvider(
            '6Ld6zQIuAAAAACinXuT2S9H_BAVrs-X6vifg1eVg',
          ),
          providerAndroid: AndroidDebugProvider(
            debugToken: '293F7BA9-886D-419C-971B-1CDE516EFF37',
          ),
          providerApple: AppleDebugProvider(),
        )
        .timeout(const Duration(seconds: 3), onTimeout: () {});
  } catch (e) {
    debugPrint('AppCheck activate error: $e');
  }

  await SettingsProvider.init();

  try {
    final rememberMe = SettingsProvider.prefs.getBool('rememberMe') ?? false;
    if (!rememberMe && FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance
          .signOut()
          .timeout(const Duration(seconds: 2), onTimeout: () {});
      await SettingsProvider.prefs.setBool('isGuestUser', false);
    } else if (FirebaseAuth.instance.currentUser == null) {
      await SettingsProvider.prefs.setBool('isGuestUser', false);
    }
  } catch (e) {
    debugPrint('Initial signOut error: $e');
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => GamificationProvider()),
        ChangeNotifierProvider(create: (_) => ReportProvider()),
      ],
      child: const EasyBudget(),
    ),
  );
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class EasyBudget extends StatefulWidget {
  const EasyBudget({super.key});

  @override
  State<EasyBudget> createState() => _EasyBudgetState();
}

class _EasyBudgetState extends State<EasyBudget> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<GamificationProvider>(
        context,
        listen: false,
      ).checkAppOpened();
    });

    const QuickActions quickActions = QuickActions();
    quickActions.initialize((String shortcutType) {
      if (shortcutType == 'action_scan') {
        if (navigatorKey.currentContext != null) {
          Scanner.showScannerOptions(navigatorKey.currentContext!);
        }
      }
    });

    quickActions.setShortcutItems(<ShortcutItem>[
      const ShortcutItem(
        type: 'action_scan',
        localizedTitle: 'Scan Receipt',
        icon:
            'ic_scan', // You'd need an ic_scan drawable, but it falls back gracefully
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settingsProvider, child) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: settingsProvider.locale,
          themeMode: settingsProvider.themeMode,
          theme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: const Color(0xFF4F46E5),
            scaffoldBackgroundColor: const Color(0xFFF9FAFB),
            cardColor: Colors.white,
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: const Color(0xFF4F46E5),
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF121212),
            cardColor: const Color(0xFF1E1E1E),
          ),
          onGenerateRoute: (settings) {
            if (settings.name == '/main') {
              return PageRouteBuilder(
                pageBuilder: (_, _, _) => const MainNavigationScreen(),
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
              );
            }
            if (settings.name == '/profile') {
              return MaterialPageRoute(builder: (_) => const ProfilePage());
            }
            return null;
          },
          home: const RootWrapper(),
        );
      },
    );
  }
}

class RootWrapper extends StatelessWidget {
  const RootWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;

        return Consumer<SettingsProvider>(
          builder: (context, settings, child) {
            if (!settings.hasCompletedOnboarding) {
              return const LanguageSelectionPage();
            } else if (user == null) {
              return const LoginPage();
            } else {
              return const MainNavigationScreen();
            }
          },
        );
      },
    );
  }
}
