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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return StreamBuilder(
      stream: playback.player.sequenceStateStream,
      builder: (context, snapshot) {
        final track = playback.current;
        if (track == null) return const SizedBox.shrink();
        return Card(
          margin: EdgeInsets.zero,
          color: Color.alphaBlend(
            colors.primary.withValues(alpha: .09),
            colors.surfaceContainerLow,
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsetsDirectional.fromSTEB(10, 3, 8, 3),
            horizontalTitleGap: 10,
            minTileHeight: 60,
            leading: Cover(track.cover, size: 44),
            titleTextStyle: theme.textTheme.titleSmall,
            subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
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
    final colors = theme.colorScheme;
    const headerRadius = BorderRadius.vertical(bottom: Radius.circular(26));
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        backgroundColor: const Color(0xff46318d),
        foregroundColor: Colors.white,
        titleTextStyle: theme.textTheme.headlineSmall?.copyWith(
          color: Colors.white,
        ),
        title: const Text('در حال پخش'),
        shape: const RoundedRectangleBorder(borderRadius: headerRadius),
        clipBehavior: Clip.antiAlias,
        leadingWidth: 68,
        leading: ModalRoute.of(context)?.impliesAppBarDismissal == true
            ? Center(
                child: BackButton(
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0x29ffffff),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              )
            : null,
        flexibleSpace: const SizedBox.expand(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: headerRadius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff443095), Color(0xff713c9b)],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: StreamBuilder(
          stream: playback.player.sequenceStateStream,
          builder: (context, snapshot) {
            final track = playback.current;
            if (track == null) {
              return const StatusPane('آهنگی برای پخش انتخاب نشده است.');
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PlayerArtwork(track.cover),
                      const SizedBox(height: 16),
                      Text(
                        track.title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          track.artist,
                          track.album,
                        ].where((value) => value.isNotEmpty).join(' · '),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _PlaybackControls(playback, duration: track.duration),
                      const SizedBox(height: 12),
                      IconButtonTheme(
                        data: IconButtonThemeData(
                          style: IconButton.styleFrom(
                            backgroundColor: colors.surfaceContainerHigh,
                            disabledBackgroundColor: colors.surfaceContainerLow,
                            minimumSize: const Size.square(48),
                          ),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (signedIn) FavoriteButton(track),
                            if (signedIn)
                              IconButton(
                                tooltip: 'افزودن به پلی‌لیست',
                                onPressed: () =>
                                    addToPlaylist(context, ref, track),
                                icon: const Icon(Icons.playlist_add_rounded),
                              ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                backgroundColor: colors.surfaceContainerHigh,
                                minimumSize: const Size(0, 48),
                              ),
                              icon: const Icon(Icons.equalizer_rounded),
                              label: const Text('اکولایزر'),
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) =>
                                    _EqualizerDialog(playback.equalizer),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _PlayerArtwork extends StatelessWidget {
  const _PlayerArtwork(this.url);
  final String? url;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => Center(
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [colors.secondaryContainer, colors.surfaceContainer],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Cover(
                url,
                size: (constraints.maxWidth - 24).clamp(0.0, 300.0).toDouble(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaybackControls extends StatelessWidget {
  const _PlaybackControls(this.playback, {required this.duration});
  final Playback playback;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final player = playback.player;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        child: Column(
          children: [
            _Progress(player, fallback: duration),
            const SizedBox(height: 12),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  IconButton.filledTonal(
                    tooltip: 'آهنگ قبلی',
                    onPressed: player.hasPrevious
                        ? () => _audioAction(context, player.seekToPrevious)
                        : null,
                    icon: const Icon(Icons.skip_previous_rounded, size: 29),
                  ),
                  _PlayPause(playback, large: true),
                  IconButton.filledTonal(
                    tooltip: 'آهنگ بعدی',
                    onPressed: player.hasNext
                        ? () => _audioAction(context, player.seekToNext)
                        : null,
                    icon: const Icon(Icons.skip_next_rounded, size: 29),
                  ),
                ],
              ),
            ),
          ],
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
    final colors = Theme.of(context).colorScheme;
    final size = large ? 68.0 : 48.0;
    return StreamBuilder(
      stream: playback.player.playerStateStream,
      initialData: playback.player.playerState,
      builder: (context, snapshot) {
        final state = snapshot.data!;
        if (state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering) {
          return Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: large ? 26 : 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.onPrimaryContainer,
              ),
            ),
          );
        }
        final playing =
            state.playing && state.processingState != ProcessingState.completed;
        return SizedBox.square(
          dimension: size,
          child: IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: large ? colors.primary : colors.primaryContainer,
              foregroundColor: large
                  ? colors.onPrimary
                  : colors.onPrimaryContainer,
            ),
            tooltip: playing ? 'توقف موقت' : 'پخش',
            onPressed: () => _audioAction(context, playback.toggle),
            icon: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: large ? 38 : 27,
            ),
          ),
        );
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
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final timeStyle = theme.textTheme.labelMedium?.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        );
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              Slider(
                value: value,
                max: max > 0 ? max : 1,
                activeColor: colors.primary,
                inactiveColor: colors.surfaceContainerHighest,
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      clock(Duration(milliseconds: value.round())),
                      style: timeStyle?.copyWith(color: colors.primary),
                    ),
                    Text(
                      clock(total),
                      style: timeStyle?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AlertDialog(
      title: Row(
        spacing: 10,
        children: [
          Icon(Icons.equalizer_rounded, color: colors.primary),
          const Flexible(child: Text('اکولایزر')),
        ],
      ),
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(18),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile(
                      title: Text('فعال', style: theme.textTheme.titleSmall),
                      value: widget.equalizer.enabled,
                      onChanged: (enabled) async {
                        await _audioAction(
                          context,
                          () => widget.equalizer.setEnabled(enabled),
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainer,
                      border: Border.all(color: colors.outlineVariant),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        for (final (index, band)
                            in parameters.bands.indexed) ...[
                          if (index > 0)
                            Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: colors.outlineVariant,
                            ),
                          StreamBuilder(
                            stream: band.gainStream,
                            initialData: band.gain,
                            builder: (context, gain) => Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Column(
                                children: [
                                  Text(
                                    '${band.centerFrequency.round()} Hz',
                                    textDirection: TextDirection.ltr,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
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
                          ),
                        ],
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
