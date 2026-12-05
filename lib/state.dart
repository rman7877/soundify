import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:local_auth/local_auth.dart';
import 'package:safe_device/safe_device.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/api.dart';
import 'data/models.dart';
import 'data/repository.dart';

final apiProvider = Provider((ref) {
  final client = ApiClient();
  ref.onDispose(client.close);
  return client;
});

final repositoryProvider = Provider(
  (ref) => SoundifyRepository(ref.watch(apiProvider)),
);
final sessionProvider = NotifierProvider<Session, SessionState>(Session.new);

enum SessionPhase { splash, onboarding, signedOut, guest, signedIn }

typedef SessionState = ({SessionPhase phase, bool biometric});

class Session extends Notifier<SessionState> {
  final _localAuth = LocalAuthentication();
  late final _preferences = SharedPreferencesAsync();
  static const _onboarded = 'onboardingCompleted';

  ApiClient get _api => ref.read(apiProvider);

  @override
  SessionState build() {
    _api.onExpired = () {
      if (ref.mounted) {
        state = (phase: SessionPhase.signedOut, biometric: false);
      }
    };
    Future.microtask(_restore);
    return (phase: SessionPhase.splash, biometric: false);
  }

  Future<void> _restore() async {
    // Keep the splash logo on screen for a moment, even if storage is fast.
    final splashDelay = Future<void>.delayed(const Duration(milliseconds: 800));
    try {
      final completed = await _preferences.getBool(_onboarded) ?? false;
      await splashDelay;
      if (!ref.mounted) return;
      if (!completed) {
        state = (phase: SessionPhase.onboarding, biometric: false);
        return;
      }
      final hasSession = await _api.restore();
      final biometric = hasSession && _api.biometricEnabled;
      if (!ref.mounted) return;
      state = (
        phase: hasSession && !biometric
            ? SessionPhase.signedIn
            : SessionPhase.signedOut,
        biometric: biometric,
      );
    } catch (_) {
      if (ref.mounted) {
        state = (phase: SessionPhase.signedOut, biometric: false);
      }
    }
  }

  Future<void> finishOnboarding() async {
    await _preferences.setBool(_onboarded, true);
    if (ref.mounted) state = (phase: SessionPhase.signedOut, biometric: false);
  }

  void continueAsGuest() {
    state = (phase: SessionPhase.guest, biometric: state.biometric);
  }

  Future<void> signIn(Tokens tokens, {String? email}) async {
    await _api.saveTokens(tokens, email: email);
    if (ref.mounted) {
      state = (phase: SessionPhase.signedIn, biometric: _api.biometricEnabled);
    }
  }

  Future<bool> unlock() async {
    final accepted = await _authenticate();
    if (!accepted || !ref.mounted) return false;
    _api.unlock();
    state = (phase: SessionPhase.signedIn, biometric: true);
    return true;
  }

  Future<bool> biometricsAvailable() async =>
      (await _localAuth.getAvailableBiometrics()).isNotEmpty;

  Future<bool> setBiometric(bool enabled) async {
    if (enabled && !await _authenticate()) return false;
    if (!ref.mounted || state.phase != SessionPhase.signedIn) return false;
    await _api.setBiometric(enabled);
    if (ref.mounted) state = (phase: state.phase, biometric: enabled);
    return true;
  }

  Future<bool> _authenticate() => _localAuth.authenticate(
    localizedReason: 'برای دسترسی به حساب Soundify هویت خود را تأیید کنید',
    biometricOnly: true,
  );

  Future<void> signOut() async {
    await _api.signOut();
    if (ref.mounted) state = (phase: SessionPhase.signedOut, biometric: false);
  }
}

final signedInProvider = Provider(
  (ref) => ref.watch(
    sessionProvider.select((s) => s.phase == SessionPhase.signedIn),
  ),
);

final featuredProvider = FutureProvider(
  (ref) => ref.watch(repositoryProvider).tracks(featured: true),
);

// Category chips: the server has no genre field, so artists are used.
// Featured artists come first, then artists from a bigger page of all tracks
// (the default page of 20 usually has only one artist).
final artistsProvider = FutureProvider((ref) async {
  final repository = ref.watch(repositoryProvider);
  final pages = await Future.wait([
    repository.tracks(featured: true),
    repository.tracks(pageSize: 50),
  ]);
  return {
    for (final page in pages)
      for (final track in page.tracks)
        if (track.artist.isNotEmpty && track.artist != 'Unknown Artist')
          track.artist,
  }.toList();
});

final profileProvider = FutureProvider.autoDispose((ref) async {
  if (!ref.watch(signedInProvider)) return null;
  return ref.watch(repositoryProvider).profile();
});

final deviceProvider = FutureProvider.autoDispose((ref) async {
  Future<bool?> check(Future<bool> result) async {
    try {
      return await result;
    } catch (_) {
      return null;
    }
  }

  final checks = await Future.wait([
    check(SafeDevice.isJailBrokenCustom),
    check(SafeDevice.isRealDevice),
  ]);
  return (rooted: checks[0], realDevice: checks[1]);
});

final biometricAvailableProvider = FutureProvider.autoDispose(
  (ref) => ref.read(sessionProvider.notifier).biometricsAvailable(),
);

final playlistsProvider = FutureProvider.autoDispose((ref) async {
  if (!ref.watch(signedInProvider)) return <Playlist>[];
  return ref.watch(repositoryProvider).playlists();
});

final playlistProvider = FutureProvider.autoDispose.family(
  (ref, int id) => ref.watch(repositoryProvider).playlist(id),
);

final favoritesProvider = AsyncNotifierProvider<Favorites, List<Track>>(
  Favorites.new,
);

class Favorites extends AsyncNotifier<List<Track>> {
  final _pending = <String>{};
  int _load = 0;

  @override
  Future<List<Track>> build() async {
    _load++;
    if (!ref.watch(signedInProvider)) return [];
    return ref.watch(repositoryProvider).favorites();
  }

  Future<void> toggle(Track track) async {
    final before = state.asData?.value;
    if (before == null || !_pending.add(track.id)) return;
    final load = _load;
    final index = before.indexWhere((item) => item.id == track.id);
    final liked = index >= 0;
    state = AsyncData(
      liked
          ? before.where((item) => item.id != track.id).toList()
          : [track, ...before],
    );
    try {
      await ref.read(repositoryProvider).setFavorite(track.id, !liked);
    } catch (_) {
      final current = state.asData?.value;
      if (ref.mounted && load == _load && current != null) {
        final restored = current.where((item) => item.id != track.id).toList();
        if (liked) restored.insert(index.clamp(0, restored.length), track);
        state = AsyncData(restored);
      }
      rethrow;
    } finally {
      _pending.remove(track.id);
    }
  }
}

final playbackProvider = Provider((ref) {
  final playback = Playback();
  ref.onDispose(() => unawaited(playback.player.dispose()));
  return playback;
});

class Playback {
  Playback() {
    player = AudioPlayer(
      maxSkipsOnError: 2,
      audioPipeline: AudioPipeline(androidAudioEffects: [equalizer]),
    );
  }

  final equalizer = AndroidEqualizer();
  late final AudioPlayer player;
  Track? get current {
    final item = player.sequenceState.currentSource?.tag;
    return item is MediaItem ? _tracks[item.id] : null;
  }

  Map<String, Track> _tracks = {};
  bool _starting = false;

  Future<void> start(List<Track> tracks, Track selected) async {
    if (_starting) return;
    _starting = true;
    try {
      await player.pause();
      _tracks = {for (final track in tracks) track.id: track};
      await player.setAudioSources([
        for (final track in tracks)
          AudioSource.uri(
            track.stream,
            tag: MediaItem(
              id: track.id,
              title: track.title,
              artist: track.artist,
              album: track.album,
              artUri: track.cover == null ? null : Uri.tryParse(track.cover!),
              duration: track.duration,
            ),
          ),
      ], initialIndex: tracks.indexWhere((track) => track.id == selected.id));
      _play();
    } finally {
      _starting = false;
    }
  }

  // play completes when playback stops. The error stream reports play failures.
  void _play() => unawaited(player.play().catchError((Object _) {}));

  Future<void> toggle() async {
    if (player.playing && player.processingState != ProcessingState.completed) {
      await player.pause();
      return;
    }
    if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero);
    }
    _play();
  }
}
