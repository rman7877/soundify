import 'package:dio/dio.dart';

import 'api.dart';
import 'models.dart';

class SoundifyRepository {
  const SoundifyRepository(this.api);

  final ApiClient api;
  Dio get _dio => api.dio;

  Future<void> register(String email, String username, String password) async {
    await _dio.post<void>(
      '/auth/register',
      data: {'email': email, 'username': username, 'password': password},
    );
  }

  Future<Tokens> login(String email, String password) async => Tokens.fromJson(
    await _post('/auth/login', {'email': email, 'password': password}),
  );

  Future<int> sendCode(String email, {required bool reset}) async {
    final json = await _post(
      reset ? '/auth/password/reset/request' : '/auth/otp/request',
      {'email': email},
    );
    return json['resend_after'] as int? ?? 60;
  }

  Future<Tokens?> verifyEmail(String email, String code) async {
    final data = await _post('/auth/otp/verify', {
      'email': email,
      'code': code,
    });
    return data['access'] is String && data['refresh'] is String
        ? Tokens.fromJson(data)
        : null;
  }

  Future<void> resetPassword(String email, String code, String password) async {
    await _post('/auth/password/reset/confirm', {
      'email': email,
      'code': code,
      'new_password': password,
    });
  }

  Future<Json> profile() => _get('/users/me', options: ApiClient.private());

  Future<TrackPage> tracks({
    String query = '',
    bool featured = false,
    String? artist,
    int page = 1,
    int? pageSize,
  }) async => TrackPage.fromJson(
    await _get(
      featured ? '/tracks/featured' : '/tracks',
      query: {
        'page': page,
        if (query.isNotEmpty) 'q': query,
        'artist': ?artist,
        'page_size': ?pageSize,
      },
    ),
  );

  Future<List<Track>> favorites() => _allPages('/favorites', Track.fromJson);

  Future<void> setFavorite(String id, bool liked) async {
    if (liked) {
      await _dio.post<void>(
        '/favorites',
        data: {'track_id': id},
        options: ApiClient.private(),
      );
    } else {
      await _dio.delete<void>(
        '/favorites/${Uri.encodeComponent(id)}',
        options: ApiClient.private(),
      );
    }
  }

  Future<List<Playlist>> playlists() =>
      _allPages('/playlists', Playlist.fromJson);

  Future<({Playlist playlist, List<Track> tracks})> playlist(int id) async {
    final data = await _get('/playlists/$id', options: ApiClient.private());
    final tracks = (data['tracks'] as List)
        .cast<Json>()
        .map(Track.fromJson)
        .toList();
    return (playlist: Playlist.fromJson(data), tracks: tracks);
  }

  Future<void> savePlaylist(String name, String description, {int? id}) async {
    final data = {'name': name, 'description': description};
    if (id == null) {
      await _dio.post<void>(
        '/playlists',
        data: data,
        options: ApiClient.private(),
      );
    } else {
      await _dio.patch<void>(
        '/playlists/$id',
        data: data,
        options: ApiClient.private(),
      );
    }
  }

  Future<void> deletePlaylist(int id) async {
    await _dio.delete<void>('/playlists/$id', options: ApiClient.private());
  }

  Future<void> addTrack(int id, String track) async {
    await _dio.post<void>(
      '/playlists/$id/tracks',
      data: {'track_id': track},
      options: ApiClient.private(),
    );
  }

  Future<void> removeTrack(int id, String track) async {
    await _dio.delete<void>(
      '/playlists/$id/tracks/${Uri.encodeComponent(track)}',
      options: ApiClient.private(),
    );
  }

  Future<List<T>> _allPages<T>(String path, T Function(Json) parse) async {
    final result = <T>[];
    for (var page = 1; ; page++) {
      final data = await _get(
        path,
        options: ApiClient.private(),
        query: {'page': page, 'page_size': 50},
      );
      result.addAll((data['results'] as List).cast<Json>().map(parse));
      if (data['next'] == null) return result;
    }
  }

  Future<Json> _post(String path, Json data) async =>
      (await _dio.post<Json>(path, data: data)).data!;

  Future<Json> _get(String path, {Options? options, Json? query}) async =>
      (await _dio.get<Json>(
        path,
        options: options,
        queryParameters: query,
      )).data!;
}
