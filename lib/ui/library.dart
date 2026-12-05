import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api.dart';
import '../data/models.dart';
import '../state.dart';
import 'catalog.dart';
import 'shared.dart';

const _libraryGradient = [Color(0xff782155), Color(0xffa52c62)];
const _profileGradient = [Color(0xff963a16), Color(0xffb94716)];
const _pagePadding = EdgeInsets.fromLTRB(16, 14, 16, 12);

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xffffa9cc)
        : _libraryGradient.last;
    const title = 'کتابخانه';
    const subtitle = 'پلی‌لیست‌ها و علاقه‌مندی‌ها';
    const badge = Icon(Icons.library_music_outlined);
    if (!ref.watch(signedInProvider)) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeader(
            title: title,
            subtitle: subtitle,
            colors: _libraryGradient,
            action: badge,
          ),
          Expanded(
            child: SignInPane(
              'برای دیدن پلی‌لیست‌ها و علاقه‌مندی‌ها وارد شوید.',
            ),
          ),
        ],
      );
    }
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(
            title: title,
            subtitle: subtitle,
            colors: _libraryGradient,
            action: badge,
            child: _LibraryTabs(),
          ),
          Expanded(
            child: TabBarView(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: _pagePadding,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _libraryGradient.last,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => editPlaylist(context, ref),
                        icon: const Icon(Icons.add),
                        label: const Text('پلی‌لیست جدید'),
                      ),
                    ),
                    Expanded(
                      child: AsyncPane(
                        value: ref.watch(playlistsProvider),
                        onRetry: () => ref.invalidate(playlistsProvider),
                        data: (playlists) => playlists.isEmpty
                            ? const StatusPane(
                                'هنوز پلی‌لیستی نساخته‌اید.',
                                icon: Icons.queue_music,
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  12,
                                ),
                                itemCount: playlists.length,
                                itemBuilder: (context, index) {
                                  final playlist = playlists[index];
                                  return _SectionCard(
                                    child: ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 5,
                                          ),
                                      leading: _TintedIcon(
                                        Icons.queue_music,
                                        color: accent,
                                      ),
                                      title: Text(playlist.name),
                                      subtitle: Text(
                                        '${faNumber(playlist.trackCount)} آهنگ',
                                      ),
                                      trailing: const Icon(Icons.chevron_left),
                                      onTap: () => context.push(
                                        '/playlist/${playlist.id}',
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
                AsyncPane(
                  value: ref.watch(favoritesProvider),
                  onRetry: () => ref.invalidate(favoritesProvider),
                  data: (tracks) => tracks.isEmpty
                      ? const StatusPane(
                          'هنوز آهنگی را لایک نکرده‌اید.',
                          icon: Icons.favorite_border,
                        )
                      : ListView.builder(
                          padding: _pagePadding,
                          itemCount: tracks.length,
                          itemBuilder: (context, i) => _SectionCard(
                            key: ValueKey(tracks[i].id),
                            child: TrackTile(tracks[i], queue: tracks),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryTabs extends StatelessWidget {
  const _LibraryTabs();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final shape = BorderRadius.circular(24);
    return Material(
      color: const Color(0x29ffffff),
      borderRadius: shape,
      clipBehavior: Clip.antiAlias,
      child: TabBar(
        labelColor: _libraryGradient.first,
        unselectedLabelColor: Colors.white,
        labelStyle: text.titleSmall,
        unselectedLabelStyle: text.titleSmall,
        labelPadding: const EdgeInsets.symmetric(horizontal: 8),
        dividerHeight: 0,
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.all(4),
        indicator: BoxDecoration(color: Colors.white, borderRadius: shape),
        tabs: const [
          Tab(text: 'پلی‌لیست‌ها'),
          Tab(text: 'علاقه‌مندی‌ها'),
        ],
      ),
    );
  }
}

class PlaylistPage extends ConsumerStatefulWidget {
  const PlaylistPage({super.key, required this.id});
  final int id;

  @override
  ConsumerState<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends ConsumerState<PlaylistPage> {
  bool _busy = false;

  Future<void> _removeTrack(Track track) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(repositoryProvider).removeTrack(widget.id, track.id);
      if (!mounted) return;
      ref.invalidate(playlistProvider(widget.id));
      ref.invalidate(playlistsProvider);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Playlist playlist) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف پلی‌لیست'),
        content: Text('«${playlist.name}» حذف شود؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(repositoryProvider).deletePlaylist(playlist.id);
      if (!mounted) return;
      ref.invalidate(playlistsProvider);
      context.go('/library');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(signedInProvider)) {
      return const SignInPane('برای دیدن پلی‌لیست وارد شوید.');
    }
    final provider = playlistProvider(widget.id);
    final value = ref.watch(provider);
    final playlist = value.maybeWhen(
      data: (result) => result.playlist,
      orElse: () => null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: playlist?.name ?? 'پلی‌لیست',
          subtitle: playlist == null
              ? null
              : '${faNumber(playlist.trackCount)} آهنگ',
          colors: _libraryGradient,
          leading: BackButton(
            color: Colors.white,
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/library');
              }
            },
          ),
          action: playlist == null
              ? null
              : PopupMenuButton<String>(
                  enabled: !_busy,
                  tooltip: 'گزینه‌های پلی‌لیست',
                  onSelected: (action) {
                    if (action == 'edit') {
                      editPlaylist(context, ref, playlist);
                    } else {
                      _delete(playlist);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text('ویرایش نام و توضیحات'),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('حذف پلی‌لیست')),
                  ],
                ),
        ),
        Expanded(
          child: AsyncPane(
            value: value,
            onRetry: () => ref.invalidate(provider),
            data: (result) => Padding(
              padding: _pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (result.playlist.description.isNotEmpty)
                    _SectionCard(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(result.playlist.description),
                      ),
                    ),
                  Expanded(
                    child: result.tracks.isEmpty
                        ? const StatusPane(
                            'از منوی کنار آهنگ‌ها به این پلی‌لیست آهنگ اضافه کنید.',
                          )
                        : ListView.builder(
                            padding: EdgeInsets.zero,
                            itemCount: result.tracks.length,
                            itemBuilder: (_, index) {
                              final track = result.tracks[index];
                              return _SectionCard(
                                child: TrackTile(
                                  track,
                                  queue: result.tracks,
                                  onRemove: _busy
                                      ? null
                                      : () => _removeTrack(track),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> editPlaylist(
  BuildContext context,
  WidgetRef ref, [
  Playlist? playlist,
]) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _PlaylistForm(playlist),
  );
  if (saved == true && context.mounted) {
    ref.invalidate(playlistsProvider);
    if (playlist != null) ref.invalidate(playlistProvider(playlist.id));
  }
}

class _PlaylistForm extends ConsumerStatefulWidget {
  const _PlaylistForm(this.playlist);
  final Playlist? playlist;

  @override
  ConsumerState<_PlaylistForm> createState() => _PlaylistFormState();
}

class _PlaylistFormState extends ConsumerState<_PlaylistForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.playlist?.name);
  late final _description = TextEditingController(
    text: widget.playlist?.description,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .savePlaylist(
            _name.text.trim(),
            _description.text.trim(),
            id: widget.playlist?.id,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.playlist == null ? 'پلی‌لیست جدید' : 'ویرایش پلی‌لیست',
      ),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                enabled: !_busy,
                decoration: const InputDecoration(labelText: 'نام'),
                validator: (value) =>
                    value!.trim().isEmpty ? 'نام را وارد کنید.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                enabled: !_busy,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'توضیحات'),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('انصراف'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'در حال ذخیره…' : 'ذخیره'),
        ),
      ],
    );
  }
}

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  bool _busy = false;

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('خروج از حساب'),
        content: const Text('از حساب کاربری خارج می‌شوید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(ref.read(sessionProvider.notifier).signOut);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.brightness == Brightness.dark
        ? const Color(0xffffac80)
        : _profileGradient.last;
    final signedIn = ref.watch(signedInProvider);
    final biometricEnabled = ref.watch(
      sessionProvider.select((state) => state.biometric),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionHeader(
          title: 'پروفایل',
          subtitle: 'حساب کاربری و امنیت',
          colors: _profileGradient,
          action: Icon(Icons.person_outline),
        ),
        Expanded(
          child: ListView(
            padding: _pagePadding,
            children: [
              if (signedIn)
                AsyncPane(
                  value: ref.watch(profileProvider),
                  onRetry: () => ref.invalidate(profileProvider),
                  data: (profile) => profile == null
                      ? const SizedBox.shrink()
                      : _SectionCard(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            leading: Cover(
                              profile['avatar_url'] as String?,
                              size: 52,
                              placeholderIcon: Icons.person_outline,
                            ),
                            title: Text(
                              (profile['display_name'] ?? profile['username'])
                                  .toString(),
                            ),
                            subtitle: Text(
                              profile['email'].toString(),
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ),
                )
              else
                const _SectionCard(
                  child: SignInPane('در حال مشاهده به‌عنوان مهمان هستید.'),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
                child: Text('امنیت دستگاه', style: theme.textTheme.titleLarge),
              ),
              _SectionCard(
                child: Column(
                  children: [
                    AsyncPane(
                      value: ref.watch(deviceProvider),
                      onRetry: () => ref.invalidate(deviceProvider),
                      data: (device) => Column(
                        children: [
                          ListTile(
                            leading: _TintedIcon(
                              Icons.shield_outlined,
                              color: accent,
                            ),
                            title: const Text('دسترسی روت'),
                            subtitle: Text(switch (device.rooted) {
                              true => 'شناسایی شد',
                              false => 'شناسایی نشد',
                              null => 'نامشخص',
                            }),
                          ),
                          const _ProfileDivider(),
                          ListTile(
                            leading: _TintedIcon(
                              Icons.phone_android_outlined,
                              color: accent,
                            ),
                            title: const Text('محیط اجرا'),
                            subtitle: Text(switch (device.realDevice) {
                              true => 'دستگاه واقعی',
                              false => 'شبیه‌ساز',
                              null => 'نامشخص',
                            }),
                          ),
                        ],
                      ),
                    ),
                    if (signedIn) ...[
                      const _ProfileDivider(),
                      AsyncPane(
                        value: ref.watch(biometricAvailableProvider),
                        onRetry: () =>
                            ref.invalidate(biometricAvailableProvider),
                        data: (available) => SwitchListTile(
                          secondary: _TintedIcon(
                            Icons.fingerprint,
                            color: accent,
                          ),
                          title: const Text('ورود بیومتریک'),
                          subtitle: Text(
                            available
                                ? 'اثر انگشت یا چهرهٔ ثبت‌شدهٔ دستگاه'
                                : 'بیومتریک در دسترس نیست یا ثبت نشده است.',
                          ),
                          value: biometricEnabled,
                          onChanged: _busy || !(available || biometricEnabled)
                              ? null
                              : (value) => _run(() async {
                                  final ok = await ref
                                      .read(sessionProvider.notifier)
                                      .setBiometric(value);
                                  if (!ok && context.mounted) {
                                    showMessage(
                                      context,
                                      'احراز هویت انجام نشد.',
                                    );
                                  }
                                }),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (signedIn)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: _busy ? null : _signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('خروج از حساب'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.colors,
    this.subtitle,
    this.leading,
    this.action,
    this.child,
  });

  final String title;
  final List<Color> colors;
  final String? subtitle;
  final Widget? leading;
  final Widget? action;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 12,
            children: [
              if (leading != null) _HeaderIcon(child: leading!),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: text.headlineMedium?.copyWith(color: Colors.white),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: text.bodyMedium?.copyWith(
                          color: const Color(0xfff7eaf0),
                        ),
                      ),
                  ],
                ),
              ),
              if (action != null) _HeaderIcon(child: action!),
            ],
          ),
          if (child != null) ...[const SizedBox(height: 14), child!],
        ],
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0x29ffffff),
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: SizedBox.square(
      dimension: 48,
      child: Center(
        child: IconTheme.merge(
          data: const IconThemeData(color: Colors.white),
          child: child,
        ),
      ),
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTileTheme(
        data: ListTileThemeData(
          titleTextStyle: theme.textTheme.titleMedium,
          subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          iconColor: theme.colorScheme.onSurfaceVariant,
        ),
        child: child,
      ),
    );
  }
}

class _TintedIcon extends StatelessWidget {
  const _TintedIcon(this.icon, {required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Icon(icon, color: color, size: 22),
  );
}

class _ProfileDivider extends StatelessWidget {
  const _ProfileDivider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: Theme.of(context).colorScheme.outlineVariant,
  );
}
