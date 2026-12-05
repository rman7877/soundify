import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../state.dart';
import 'catalog.dart';
import 'shared.dart';

Future<void> _audioAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (_) {
    if (context.mounted) showMessage(context, 'کنترل پخش انجام نشد.');
  }
}

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(playbackProvider);
    return StreamBuilder(
      stream: playback.player.sequenceStateStream,
      builder: (context, snapshot) {
        final track = playback.current;
        if (track == null) return const SizedBox.shrink();
        return Card(
          margin: const EdgeInsets.fromLTRB(10, 4, 10, 0),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            dense: true,
            leading: Cover(track.cover, size: 42),
            title: Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _PlayPause(playback),
            onTap: () => context.push('/player'),
          ),
        );
      },
    );
  }
}

class PlayerPage extends ConsumerWidget {
  const PlayerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(playbackProvider);
    final signedIn = ref.watch(signedInProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('در حال پخش')),
      body: SafeArea(
        child: StreamBuilder(
          stream: playback.player.sequenceStateStream,
          builder: (context, snapshot) {
            final track = playback.current;
            if (track == null) {
              return const StatusPane('آهنگی برای پخش انتخاب نشده است.');
            }
            return LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 22),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Cover(
                            track.cover,
                            size: (constraints.maxWidth - 48)
                                .clamp(72, 340)
                                .toDouble(),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          track.title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          [
                            track.artist,
                            track.album,
                          ].where((value) => value.isNotEmpty).join(' · '),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _Progress(playback.player, fallback: track.duration),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'آهنگ قبلی',
                                onPressed: playback.player.hasPrevious
                                    ? () => _audioAction(
                                        context,
                                        playback.player.seekToPrevious,
                                      )
                                    : null,
                                icon: const Icon(Icons.skip_previous, size: 32),
                              ),
                              const SizedBox(width: 12),
                              _PlayPause(playback, large: true),
                              const SizedBox(width: 12),
                              IconButton(
                                tooltip: 'آهنگ بعدی',
                                onPressed: playback.player.hasNext
                                    ? () => _audioAction(
                                        context,
                                        playback.player.seekToNext,
                                      )
                                    : null,
                                icon: const Icon(Icons.skip_next, size: 32),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 5,
                          children: [
                            if (signedIn) FavoriteButton(track),
                            if (signedIn)
                              IconButton(
                                tooltip: 'افزودن به پلی‌لیست',
                                onPressed: () =>
                                    addToPlaylist(context, ref, track),
                                icon: const Icon(Icons.playlist_add),
                              ),
                            TextButton.icon(
                              icon: const Icon(Icons.equalizer),
                              label: const Text('اکولایزر'),
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) =>
                                    _EqualizerDialog(playback.equalizer),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PlayPause extends StatelessWidget {
  const _PlayPause(this.playback, {this.large = false});
  final Playback playback;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: playback.player.playerStateStream,
      initialData: playback.player.playerState,
      builder: (context, snapshot) {
        final state = snapshot.data!;
        if (state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering) {
          return const Padding(
            padding: EdgeInsets.all(9),
            child: SizedBox.square(
              dimension: 26,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final playing =
            state.playing && state.processingState != ProcessingState.completed;
        final icon = Icon(
          playing ? Icons.pause : Icons.play_arrow,
          size: large ? 36 : 26,
        );
        final label = playing ? 'توقف موقت' : 'پخش';
        void toggle() => _audioAction(context, playback.toggle);
        return large
            ? IconButton.filled(onPressed: toggle, tooltip: label, icon: icon)
            : IconButton(onPressed: toggle, tooltip: label, icon: icon);
      },
    );
  }
}

class _Progress extends StatefulWidget {
  const _Progress(this.player, {required this.fallback});
  final AudioPlayer player;
  final Duration fallback;

  @override
  State<_Progress> createState() => _ProgressState();
}

class _ProgressState extends State<_Progress> {
  double? _dragging;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.player.durationStream,
    initialData: widget.player.duration,
    builder: (context, duration) => StreamBuilder(
      stream: widget.player.positionStream,
      initialData: widget.player.position,
      builder: (context, position) {
        final total = duration.data ?? widget.fallback;
        final max = total.inMilliseconds.toDouble();
        final value =
            (_dragging ??
                    (position.data ?? Duration.zero).inMilliseconds.toDouble())
                .clamp(0.0, max);
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              Slider(
                value: value,
                max: max > 0 ? max : 1,
                onChanged: max > 0
                    ? (value) => setState(() => _dragging = value)
                    : null,
                onChangeEnd: (value) async {
                  await _audioAction(
                    context,
                    () => widget.player.seek(
                      Duration(milliseconds: value.round()),
                    ),
                  );
                  if (mounted) setState(() => _dragging = null);
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(clock(Duration(milliseconds: value.round()))),
                  Text(clock(total)),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _EqualizerDialog extends StatefulWidget {
  const _EqualizerDialog(this.equalizer);
  final AndroidEqualizer equalizer;

  @override
  State<_EqualizerDialog> createState() => _EqualizerDialogState();
}

class _EqualizerDialogState extends State<_EqualizerDialog> {
  late final _parameters = widget.equalizer.parameters.timeout(
    const Duration(seconds: 4),
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('اکولایزر'),
      content: SizedBox(
        width: 310,
        child: FutureBuilder(
          future: _parameters,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('اکولایزر در این دستگاه در دسترس نیست.');
            }
            final parameters = snapshot.data;
            if (parameters == null) {
              return const Center(
                heightFactor: 1,
                child: CircularProgressIndicator(),
              );
            }
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    title: const Text('فعال'),
                    value: widget.equalizer.enabled,
                    onChanged: (enabled) async {
                      await _audioAction(
                        context,
                        () => widget.equalizer.setEnabled(enabled),
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  for (final band in parameters.bands)
                    StreamBuilder(
                      stream: band.gainStream,
                      initialData: band.gain,
                      builder: (context, gain) => Column(
                        children: [
                          Text(
                            '${band.centerFrequency.round()} Hz',
                            textDirection: TextDirection.ltr,
                          ),
                          Slider(
                            value: gain.data!.clamp(
                              parameters.minDecibels,
                              parameters.maxDecibels,
                            ),
                            min: parameters.minDecibels,
                            max: parameters.maxDecibels,
                            onChanged: widget.equalizer.enabled
                                ? (value) => _audioAction(
                                    context,
                                    () => band.setGain(value),
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('بستن'),
        ),
      ],
    );
  }
}
