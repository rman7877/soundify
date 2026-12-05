import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api.dart';
import '../data/models.dart';
import '../state.dart';
import 'catalog.dart';
import 'shared.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(signedInProvider)) {
      return const Column(
        children: [
          PageHeading('کتابخانه'),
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
        children: [
          const PageHeading('کتابخانه'),
          const TabBar(
            tabs: [
              Tab(text: 'پلی‌لیست‌ها'),
              Tab(text: 'علاقه‌مندی‌ها'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: FilledButton.tonalIcon(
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
                            ? const StatusPane('هنوز پلی‌لیستی نساخته‌اید.')
                            : ListView.builder(
                                itemCount: playlists.length,
                                itemBuilder: (context, index) {
                                  final playlist = playlists[index];
                                  return ListTile(
                                    leading: const Icon(Icons.queue_music),
                                    title: Text(playlist.name),
                                    subtitle: Text(
                                      '${playlist.trackCount} آهنگ',
                                    ),
                                    trailing: const Icon(Icons.chevron_left),
                                    onTap: () => context.push(
                                      '/playlist/${playlist.id}',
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
                          itemCount: tracks.length,
                          itemBuilder: (context, i) => TrackTile(
                            tracks[i],
                            key: ValueKey(tracks[i].id),
                            queue: tracks,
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
    return Column(
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BackButton(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/library');
              }
            },
          ),
        ),
        Expanded(
          child: AsyncPane(
            value: ref.watch(provider),
            onRetry: () => ref.invalidate(provider),
            data: (result) => Column(
              children: [
                PageHeading(
                  result.playlist.name,
                  action: PopupMenuButton<String>(
                    enabled: !_busy,
                    tooltip: 'گزینه‌های پلی‌لیست',
                    onSelected: (action) {
                      if (action == 'edit') {
                        editPlaylist(context, ref, result.playlist);
                      } else {
                        _delete(result.playlist);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('ویرایش نام و توضیحات'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('حذف پلی‌لیست'),
                      ),
                    ],
                  ),
                ),
                if (result.playlist.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    child: Text(result.playlist.description),
                  ),
                Expanded(
                  child: result.tracks.isEmpty
                      ? const StatusPane(
                          'از منوی کنار آهنگ‌ها به این پلی‌لیست آهنگ اضافه کنید.',
                        )
                      : ListView.builder(
                          itemCount: result.tracks.length,
                          itemBuilder: (_, index) {
                            final track = result.tracks[index];
                            return TrackTile(
                              track,
                              queue: result.tracks,
                              onRemove: _busy
                                  ? null
                                  : () => _removeTrack(track),
                            );
                          },
                        ),
                ),
              ],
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
    final signedIn = ref.watch(signedInProvider);
    final biometricEnabled = ref.watch(
      sessionProvider.select((state) => state.biometric),
    );
    return Column(
      children: [
        const PageHeading('پروفایل'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            children: [
              if (signedIn)
                AsyncPane(
                  value: ref.watch(profileProvider),
                  onRetry: () => ref.invalidate(profileProvider),
                  data: (profile) => profile == null
                      ? const SizedBox.shrink()
                      : Card(
                          child: ListTile(
                            leading: Cover(
                              profile['avatar_url'] as String?,
                              size: 44,
                            ),
                            title: Text(
                              (profile['display_name'] ?? profile['username'])
                                  .toString(),
                            ),
                            subtitle: Text(profile['email'].toString()),
                          ),
                        ),
                )
              else
                const SignInPane('در حال مشاهده به‌عنوان مهمان هستید.'),
              const SizedBox(height: 18),
              Text(
                'امنیت دستگاه',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              AsyncPane(
                value: ref.watch(deviceProvider),
                onRetry: () => ref.invalidate(deviceProvider),
                data: (device) => Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.shield_outlined),
                      title: const Text('دسترسی روت'),
                      subtitle: Text(switch (device.rooted) {
                        true => 'شناسایی شد',
                        false => 'شناسایی نشد',
                        null => 'نامشخص',
                      }),
                    ),
                    ListTile(
                      leading: const Icon(Icons.phone_android_outlined),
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
                AsyncPane(
                  value: ref.watch(biometricAvailableProvider),
                  onRetry: () => ref.invalidate(biometricAvailableProvider),
                  data: (available) {
                    return SwitchListTile(
                      secondary: const Icon(Icons.fingerprint),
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
                                showMessage(context, 'احراز هویت انجام نشد.');
                              }
                            }),
                    );
                  },
                ),
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(ref.read(sessionProvider.notifier).signOut),
                  icon: const Icon(Icons.logout),
                  label: const Text('خروج از حساب'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
