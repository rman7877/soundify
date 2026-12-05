typedef Json = Map<String, dynamic>;

class Tokens {
  const Tokens(this.access, this.refresh);

  factory Tokens.fromJson(Json json) =>
      Tokens(json['access'] as String, json['refresh'] as String);

  final String access;
  final String refresh;

  Json toJson() => {'access': access, 'refresh': refresh};
}

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.cover,
    required this.duration,
    required this.stream,
  });

  factory Track.fromJson(Json json) => Track(
    id: json['id'] as String,
    title: json['title'] as String,
    artist: json['artist'] as String? ?? '',
    album: json['album'] as String? ?? '',
    cover: json['cover_url'] as String?,
    duration: Duration(seconds: (json['duration'] as num?)?.toInt() ?? 0),
    stream: Uri.parse(json['stream_url'] as String),
  );

  final String id;
  final String title;
  final String artist;
  final String album;
  final String? cover;
  final Duration duration;
  final Uri stream;
}

class Playlist {
  const Playlist(this.id, this.name, this.description, this.trackCount);

  factory Playlist.fromJson(Json json) => Playlist(
    json['id'] as int,
    json['name'] as String,
    json['description'] as String? ?? '',
    json['track_count'] as int? ?? 0,
  );

  final int id;
  final String name;
  final String description;
  final int trackCount;
}

class TrackPage {
  TrackPage.fromJson(Json json)
    : tracks = (json['results'] as List)
          .cast<Json>()
          .map(Track.fromJson)
          .toList(),
      hasNext = json['next'] != null;

  final List<Track> tracks;
  final bool hasNext;
}
