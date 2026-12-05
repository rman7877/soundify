import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'state.dart';
import 'ui/auth.dart';
import 'ui/catalog.dart';
import 'ui/library.dart';
import 'ui/player.dart';
import 'ui/shared.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'ir.soundify.soundify.playback',
    androidNotificationChannelName: 'پخش موسیقی Soundify',
    androidNotificationIcon: 'drawable/soundify_logo',
    androidStopForegroundOnPause: false,
  );
  await (await AudioSession.instance).configure(
    const AudioSessionConfiguration.music(),
  );
  runApp(const ProviderScope(child: SoundifyApp()));
}

final _routerProvider = Provider((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(
    sessionProvider.select((state) => state.phase),
    (_, _) => refresh.value++,
  );
  final router = GoRouter(
    initialLocation: '/splash',
    errorBuilder: (context, route) {
      assert(() {
        debugPrint(route.error?.message.split('\n').take(25).join('\n'));
        return true;
      }());
      return Scaffold(
        body: StatusPane(
          'این صفحه در دسترس نیست.',
          action: OutlinedButton(
            onPressed: () => context.go('/home'),
            child: const Text('بازگشت'),
          ),
        ),
      );
    },
    refreshListenable: refresh,
    redirect: (_, route) {
      final phase = ref.read(sessionProvider).phase;
      final path = route.matchedLocation;
      final authPage = path == '/login' || path.startsWith('/login/');
      if (phase == SessionPhase.splash) {
        return path == '/splash' ? null : '/splash';
      }
      if (phase == SessionPhase.onboarding) {
        return path == '/welcome' ? null : '/welcome';
      }
      if (phase == SessionPhase.signedOut) return authPage ? null : '/login';
      if (phase == SessionPhase.signedIn && authPage) return '/home';
      if (path == '/splash' || path == '/welcome') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashPage()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomePage()),
      GoRoute(
        path: '/login',
        builder: (_, _) => const AuthPage(),
        routes: [
          GoRoute(
            path: 'register',
            builder: (_, _) => const AuthPage(mode: AuthMode.register),
          ),
          GoRoute(
            path: 'otp',
            builder: (_, route) => AuthPage(
              mode: AuthMode.otp,
              challenge: route.extra as AuthChallenge?,
            ),
          ),
          GoRoute(
            path: 'reset',
            builder: (_, _) => const AuthPage(mode: AuthMode.reset),
          ),
        ],
      ),
      ShellRoute(
        builder: (_, route, child) =>
            AppShell(path: route.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomePage()),
          GoRoute(path: '/search', builder: (_, _) => const SearchPage()),
          GoRoute(path: '/library', builder: (_, _) => const LibraryPage()),
          GoRoute(path: '/profile', builder: (_, _) => const ProfilePage()),
          GoRoute(
            path: '/playlist/:id',
            builder: (_, route) =>
                PlaylistPage(id: int.parse(route.pathParameters['id']!)),
          ),
        ],
      ),
      GoRoute(path: '/player', builder: (_, _) => const PlayerPage()),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class SoundifyApp extends ConsumerWidget {
  const SoundifyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xffb498f3),
      brightness: Brightness.dark,
    );
    return MaterialApp.router(
      title: 'Soundify',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colors,
        scaffoldBackgroundColor: const Color(0xff141218),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
      ),
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(_routerProvider),
    );
  }
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final StreamSubscription<dynamic> _audioErrors;
  static const _tabs = ['/home', '/search', '/library', '/profile'];

  @override
  void initState() {
    super.initState();
    _audioErrors = ref.read(playbackProvider).player.errorStream.listen((_) {
      if (mounted) showMessage(context, 'پخش آهنگ ممکن نشد. دوباره تلاش کنید.');
    });
  }

  @override
  void dispose() {
    unawaited(_audioErrors.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.path.startsWith('/playlist')
        ? 2
        : _tabs.indexOf(widget.path);
    return Scaffold(
      body: SafeArea(bottom: false, child: widget.child),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: index < 0 ? 0 : index,
            onDestinationSelected: (i) => context.go(_tabs[i]),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'خانه',
              ),
              NavigationDestination(icon: Icon(Icons.search), label: 'جست‌وجو'),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music),
                label: 'کتابخانه',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'پروفایل',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
