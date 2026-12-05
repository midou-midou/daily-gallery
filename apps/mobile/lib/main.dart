import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_controller.dart';
import 'auth/secure_token_store.dart';
import 'background/share_scheduler.dart';
import 'config.dart';
import 'data/api.dart';
import 'scope.dart';
import 'screens/login_screen.dart';
import 'screens/spaces_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!AppConfig.isConfigured) {
    runApp(const _MisconfiguredApp());
    return;
  }
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseAnonKey,
  );
  final auth = AuthController(Supabase.instance.client, SecureTokenStore());
  await auth.restore();
  // Best-effort: scheduling can be unavailable in tests or on simulators.
  try {
    await ShareScheduler.initialize();
  } catch (_) {
    // Manual sharing still works when background scheduling is unavailable.
  }
  runApp(DailyGalleryApp(auth: auth));
}

class DailyGalleryApp extends StatelessWidget {
  const DailyGalleryApp({super.key, required this.auth});

  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    return GalleryScope(
      auth: auth,
      api: GalleryApi.create(auth),
      child: MaterialApp(
        title: 'Daily Gallery',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.system,
        theme: buildGalleryTheme(brightness: Brightness.light),
        darkTheme: buildGalleryTheme(brightness: Brightness.dark),
        home: AuthGate(auth: auth),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.auth});

  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (auth.initializing) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (auth.session == null) return const LoginScreen();
        return const SpacesScreen();
      },
    );
  }
}

class _MisconfiguredApp extends StatelessWidget {
  const _MisconfiguredApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Daily Gallery is not configured.\n'
              'Pass SUPABASE_URL, SUPABASE_ANON_KEY and API_BASE_URL with --dart-define.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
