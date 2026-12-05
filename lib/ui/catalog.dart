import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api.dart';
import '../data/models.dart';
import '../state.dart';
import 'shared.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String? _artist;

  @override
  Widget build(BuildContext context) {
    final featured = ref.watch(featuredProvider);
    final artists =
        featured.asData?.value.tracks
            .map((track) => track.artist)
            .where((artist) => artist.isNotEmpty)
            .toSet() ??
        <String>{};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeading('Soundify', action: Logo(size: 38)),
        Expanded(
          child: TrackFeed(
            key: ValueKey(_artist),
            artist: _artist,
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(context, 'آهنگ‌های منتخب'),
                AsyncPane(
                  value: featured,
                  onRetry: () => ref.invalidate(featuredProvider),
                  data: (page) {
                    if (page.tracks.isEmpty) {
                      return const StatusPane('هنوز آهنگ منتخبی وجود ندارد.');
                    }
                    return SizedBox(
                      height: 186,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        itemCount: page.tracks.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final track = page.tracks[index];
                          return SizedBox(
                            width: 123,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () =>
                                  playTrack(context, ref, page.tracks, track),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Cover(track.cover, size: 123),
                                  const SizedBox(height: 6),
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
                _sectionTitle(
                  context,
                  _artist == null ? 'همهٔ آهنگ‌ها' : 'آهنگ‌های $_artist',
                ),
                if (artists.isNotEmpty)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('همهٔ خواننده‌ها'),
                          selected: _artist == null,
                          onSelected: (_) => setState(() => _artist = null),
                        ),
                        for (final artist in artists)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 8),
                            child: ChoiceChip(
                              label: Text(artist),
                              selected: _artist == artist,
                              onSelected: (selected) => setState(
                                () => _artist = selected ? artist : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  Timer? _debounce;
  String _query = '';
  bool _typing = false;

  void _changed(String value) {
    _debounce?.cancel();
    final query = value.trim();
    setState(() => _typing = query.isNotEmpty && query != _query);
    if (query.isEmpty) {
      setState(() => _query = '');
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _query = query;
        _typing = false;
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeading('جست‌وجو'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'نام آهنگ یا خواننده',
            ),
            onChanged: _changed,
          ),
        ),
        Expanded(
          child: _typing
              ? const Center(child: CircularProgressIndicator())
              : _query.isEmpty
              ? const StatusPane(
                  'نام آهنگ یا خواننده را بنویسید.',
                  icon: Icons.search,
                )
              : TrackFeed(key: ValueKey(_query), query: _query),
        ),
      ],
    );
  }
}

class TrackFeed extends ConsumerStatefulWidget {
  const TrackFeed({super.key, this.query = '', this.artist, this.header});
  final String query;
  final String? artist;
  final Widget? header;

  @override
  ConsumerState<TrackFeed> createState() => _TrackFeedState();
}

class _TrackFeedState extends ConsumerState<TrackFeed> {
  final _tracks = <Track>[];
  bool _loading = false;
  bool _hasNext = true;
  int _page = 1;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(repositoryProvider)
          .tracks(query: widget.query, artist: widget.artist, page: _page);
      if (!mounted) return;
      setState(() {
        _tracks.addAll(page.tracks);
        _hasNext = page.hasNext;
        _page++;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        if (widget.header != null) SliverToBoxAdapter(child: widget.header),
        SliverList.builder(
          itemCount: _tracks.length,
          itemBuilder: (_, index) {
            final track = _tracks[index];
            return TrackTile(track, queue: _tracks);
          },
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _loading
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(22),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : _error != null
                ? StatusPane(
                    errorText(_error!),
                    icon: Icons.cloud_off_outlined,
                    action: OutlinedButton(
                      onPressed: _load,
                      child: const Text('تلاش مجدد'),
                    ),
                  )
                : _tracks.isEmpty
                ? const StatusPane('آهنگی پیدا نشد.')
                : _hasNext
                ? Center(
                    child: TextButton(
                      onPressed: _load,
                      child: const Text('نمایش آهنگ‌های بیشتر'),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

Future<void> playTrack(
  BuildContext context,
  WidgetRef ref,
  List<Track> tracks,
  Track track,
) async {
  try {
    await ref.read(playbackProvider).start(tracks, track);
  } catch (_) {
    if (context.mounted) showMessage(context, 'پخش این آهنگ ممکن نشد.');
  }
}

class TrackTile extends ConsumerWidget {
  const TrackTile(this.track, {super.key, required this.queue, this.onRemove});
  final Track track;
  final List<Track> queue;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(signedInProvider);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      leading: Cover(track.cover),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          track.artist,
          track.album,
          clock(track.duration),
        ].where((item) => item.isNotEmpty).join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () => playTrack(context, ref, queue, track),
      trailing: signedIn
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FavoriteButton(track),
                PopupMenuButton<String>(
                  tooltip: 'گزینه‌های آهنگ',
                  onSelected: (action) {
                    if (action == 'add') {
                      addToPlaylist(context, ref, track);
                    } else {
                      onRemove?.call();
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'add',
                      child: Text('افزودن به پلی‌لیست'),
                    ),
                    if (onRemove != null)
                      const PopupMenuItem(
                        value: 'remove',
                        child: Text('حذف از این پلی‌لیست'),
                      ),
                  ],
                ),
              ],
            )
          : const Icon(Icons.play_arrow),
    );
  }
}

class FavoriteButton extends ConsumerWidget {
  const FavoriteButton(this.track, {super.key});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);
    final liked =
        favorites.asData?.value.any((item) => item.id == track.id) ?? false;
    return IconButton(
      tooltip: liked ? 'برداشتن لایک' : 'لایک آهنگ',
      color: liked ? Theme.of(context).colorScheme.primary : null,
      icon: Icon(liked ? Icons.favorite : Icons.favorite_border),
      onPressed: favorites.hasError
          ? () => ref.invalidate(favoritesProvider)
          : !favorites.hasValue
          ? null
          : () async {
              try {
                await ref.read(favoritesProvider.notifier).toggle(track);
              } catch (error) {
                if (context.mounted) showMessage(context, errorText(error));
              }
            },
    );
  }
}

Future<void> addToPlaylist(
  BuildContext context,
  WidgetRef ref,
  Track track,
) async {
  final repository = ref.read(repositoryProvider);
  final selected = await showDialog<Playlist>(
    context: context,
    builder: (_) => Consumer(
      builder: (context, dialogRef, _) => AlertDialog(
        title: const Text('افزودن به پلی‌لیست'),
        content: SizedBox(
          width: 320,
          child: AsyncPane(
            value: dialogRef.watch(playlistsProvider),
            onRetry: () => dialogRef.invalidate(playlistsProvider),
            data: (playlists) => playlists.isEmpty
                ? const Text('ابتدا در کتابخانه یک پلی‌لیست بسازید.')
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: playlists.length,
                      itemBuilder: (_, index) => ListTile(
                        title: Text(playlists[index].name),
                        onTap: () => Navigator.pop(context, playlists[index]),
                      ),
                    ),
                  ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('بستن'),
          ),
        ],
      ),
    ),
  );
  if (selected == null || !context.mounted) return;
  try {
    await repository.addTrack(selected.id, track.id);
    if (!context.mounted) return;
    ref.invalidate(playlistsProvider);
    ref.invalidate(playlistProvider(selected.id));
    showMessage(context, 'آهنگ به پلی‌لیست اضافه شد.');
  } catch (error) {
    if (context.mounted) showMessage(context, errorText(error));
  }
}

class SignInPane extends StatelessWidget {
  const SignInPane(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => StatusPane(
    message,
    icon: Icons.lock_outline,
    action: FilledButton(
      onPressed: () => context.push('/login'),
      child: const Text('ورود به حساب'),
    ),
  );
}
