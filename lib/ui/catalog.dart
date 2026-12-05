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
    final theme = Theme.of(context);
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
        const _CatalogHeader(
          title: 'Soundify',
          subtitle: 'پخش موسیقی',
          colors: [Color(0xff37309f), Color(0xff5140cc)],
          badge: Logo(size: 36),
        ),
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
                    final textScaler = MediaQuery.textScalerOf(context);
                    return SizedBox(
                      height:
                          164 +
                          textScaler.scale(22) +
                          textScaler.scale(18) +
                          textScaler.scale(18),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: page.tracks.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final track = page.tracks[index];
                          return _FeaturedCard(
                            track: track,
                            onTap: () =>
                                playTrack(context, ref, page.tracks, track),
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
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        spacing: 8,
                        children: [
                          for (final artist in [null, ...artists])
                            ChoiceChip(
                              label: Text(artist ?? 'همهٔ خواننده‌ها'),
                              labelPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              selected: _artist == artist,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerLow,
                              selectedColor:
                                  theme.colorScheme.secondaryContainer,
                              onSelected: (selected) => setState(
                                () => _artist = selected ? artist : null,
                              ),
                            ),
                        ],
                      ),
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
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}

class _CatalogHeader extends StatelessWidget {
  const _CatalogHeader({
    required this.title,
    required this.subtitle,
    required this.colors,
    this.badge,
    this.child,
  });

  final String title;
  final String subtitle;
  final List<Color> colors;
  final Widget? badge;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: text.headlineMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: text.bodyMedium?.copyWith(
                          color: const Color(0xffeef3fb),
                        ),
                      ),
                    ],
                  ),
                ),
                if (badge != null)
                  Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0x29ffffff),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: badge,
                  ),
              ],
            ),
            if (child != null) ...[const SizedBox(height: 14), child!],
          ],
        ),
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.track, required this.onTap});

  final Track track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 152,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    Cover(track.cover, size: 132),
                    PositionedDirectional(
                      end: 8,
                      bottom: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            size: 20,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                // album and duration, like the normal track rows
                Text(
                  [
                    if (track.album.isNotEmpty) track.album,
                    clock(track.duration),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
    final text = Theme.of(context).textTheme;
    const searchBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(18)),
      borderSide: BorderSide(color: Color(0x52ffffff)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CatalogHeader(
          title: 'جست‌وجو',
          subtitle: 'جست‌وجو در فهرست موسیقی',
          colors: const [Color(0xff0c516b), Color(0xff087582)],
          child: TextField(
            cursorColor: Colors.white,
            style: text.bodyLarge?.copyWith(color: Colors.white),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              prefixIconColor: Colors.white,
              hintText: 'نام آهنگ یا خواننده',
              hintStyle: text.bodyLarge?.copyWith(
                color: const Color(0xffeef3fb),
              ),
              fillColor: const Color(0x33061d2d),
              border: searchBorder,
              enabledBorder: searchBorder,
              focusedBorder: searchBorder.copyWith(
                borderSide: const BorderSide(color: Colors.white, width: 2),
              ),
            ),
            onChanged: _changed,
          ),
        ),
        const SizedBox(height: 12),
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
    final theme = Theme.of(context);
    return CustomScrollView(
      slivers: [
        if (widget.header != null) SliverToBoxAdapter(child: widget.header),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: ListTileTheme(
            data: ListTileThemeData(
              titleTextStyle: theme.textTheme.titleMedium,
              subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              iconColor: theme.colorScheme.onSurfaceVariant,
            ),
            child: SliverList.builder(
              itemCount: _tracks.length,
              itemBuilder: (_, index) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
                child: TrackTile(_tracks[index], queue: _tracks),
              ),
            ),
          ),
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
