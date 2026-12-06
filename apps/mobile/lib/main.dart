import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_controller.dart';
import 'auth/secure_token_store.dart';
import 'background/share_scheduler.dart';
import 'config.dart';
import 'data/api.dart';
import 'scope.dart';
import 'screens/join_screen.dart';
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

class DailyGalleryApp extends StatefulWidget {
  const DailyGalleryApp({super.key, required this.auth});

  final AuthController auth;

  @override
  State<DailyGalleryApp> createState() => _DailyGalleryAppState();
}

class _DailyGalleryAppState extends State<DailyGalleryApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final GalleryApi _api;
  late final StreamSubscription<Uri> _links;
  String? _pendingInvite;
  bool _joining = false;
  bool _hadSession = false;

  @override
  void initState() {
    super.initState();
    _api = GalleryApi.create(widget.auth);
    _hadSession = widget.auth.session != null;
    widget.auth.addListener(_onAuthChanged);
    _links = AppLinks().uriLinkStream.listen(
      (uri) {
        final path = uri.pathSegments;
        if (uri.scheme != 'https' ||
            uri.host != 'dailygallery.app' ||
            path.length != 2 ||
            path.first != 'join' ||
            !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(path.last)) {
          return;
        }
        _pendingInvite = path.last;
        _openInvite();
      },
      onError: (Object error) {
        debugPrint('Unable to receive an invitation link.');
      },
    );
  }

  void _onAuthChanged() {
    final hasSession = widget.auth.session != null;
    if (_hadSession && !hasSession) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.auth.session == null) {
          _navigator.currentState?.popUntil((route) => route.isFirst);
        }
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }
    _hadSession = hasSession;
    if (hasSession && _pendingInvite != null) _openInvite();
  }

  void _openInvite() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final token = _pendingInvite;
      final navigator = _navigator.currentState;
      if (!mounted ||
          token == null ||
          navigator == null ||
          widget.auth.session == null ||
          _joining) {
        return;
      }
      _pendingInvite = null;
      _joining = true;
      try {
        await navigator.push<void>(
          MaterialPageRoute(builder: (_) => JoinScreen(token: token)),
        );
      } finally {
        _joining = false;
        if (mounted && _pendingInvite != null) _openInvite();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onAuthChanged);
    unawaited(_links.cancel());
    _api.client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GalleryScope(
      auth: widget.auth,
      api: _api,
      child: MaterialApp(
        navigatorKey: _navigator,
        title: 'Daily Gallery',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.light,
        theme: buildGalleryTheme(brightness: Brightness.light),
        darkTheme: buildGalleryTheme(brightness: Brightness.dark),
        home: AuthGate(auth: widget.auth),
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
