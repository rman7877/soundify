import 'dart:async';
import 'dart:ui' show SemanticsRole;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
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
import 'ui/theme.dart';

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
        // extra keeps the email filled after OTP or password reset
        builder: (_, route) =>
            AuthPage(challenge: route.extra as AuthChallenge?),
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
    return MaterialApp.router(
      title: 'Soundify',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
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
    // listen (not read) so the auto-dispose check stays alive until it ends
    _device = ref.listenManual(deviceProvider, (_, next) {
      final rooted = next.asData?.value.rooted;
      if (rooted == true) unawaited(_warnIfRooted());
    }, fireImmediately: true);
  }

  late final ProviderSubscription<
    AsyncValue<({bool? rooted, bool? realDevice})>
  >
  _device;

  // Warn once per app run if the phone is rooted (details are in profile).
  static bool _rootWarningShown = false;

  Future<void> _warnIfRooted() async {
    if (_rootWarningShown || !mounted) return;
    _rootWarningShown = true;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.gpp_maybe_outlined),
        title: const Text('دستگاه روت شده است'),
        content: const Text(
          'روی این دستگاه دسترسی روت فعال است و اطلاعات ورود شما ممکن است '
          'در امان نباشد. با احتیاط از برنامه استفاده کنید.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('متوجه شدم'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_audioErrors.cancel());
    _device.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.path.startsWith('/playlist')
        ? 2
        : _tabs.indexOf(widget.path);
    return Scaffold(
      body: SafeArea(bottom: false, child: widget.child),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MiniPlayer(),
              const SizedBox(height: 8),
              _ShellNavigation(
                selectedIndex: index < 0 ? 0 : index,
                onSelected: (i) => context.go(_tabs[i]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShellNavigation extends StatelessWidget {
  const _ShellNavigation({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _destinations = [
    (label: 'خانه', icon: Icons.home_outlined, activeIcon: Icons.home),
    (label: 'جست‌وجو', icon: Icons.search, activeIcon: Icons.search),
    (
      label: 'کتابخانه',
      icon: Icons.library_music_outlined,
      activeIcon: Icons.library_music,
    ),
    (label: 'پروفایل', icon: Icons.person_outline, activeIcon: Icons.person),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final navigationTheme = NavigationBarTheme.of(context);

    return Material(
      color: navigationTheme.backgroundColor ?? colors.surfaceContainerLow,
      elevation: 3,
      surfaceTintColor: Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: colors.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.tabBar,
          child: Row(
            children: [
              for (final (index, destination) in _destinations.indexed)
                Expanded(
                  child: _destination(
                    context,
                    index,
                    destination.label,
                    index == selectedIndex
                        ? destination.activeIcon
                        : destination.icon,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _destination(
    BuildContext context,
    int index,
    String label,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = index == selectedIndex;
    final foreground = selected
        ? colors.onSecondaryContainer
        : colors.onSurfaceVariant;
    final indicator = NavigationBarTheme.of(context).indicatorColor;

    return MergeSemantics(
      child: Semantics(
        role: SemanticsRole.tab,
        selected: selected,
        button: true,
        enabled: true,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Tooltip(
              message: label,
              excludeFromSemantics: true,
              child: Material(
                color: selected
                    ? indicator ?? colors.secondaryContainer
                    : Colors.transparent,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onSelected(index),
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 7,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 24, color: foreground),
                        const SizedBox(height: 2),
                        MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: foreground,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!kIsWeb)
              Semantics(
                label: MaterialLocalizations.of(
                  context,
                ).tabLabel(tabIndex: index + 1, tabCount: _destinations.length),
              ),
          ],
        ),
      ),
    );
  }
}
