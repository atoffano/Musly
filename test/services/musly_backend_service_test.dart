import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musly/services/musly_backend_service.dart';

class _FakeAdapter implements HttpClientAdapter {
  final Map<String, dynamic> Function(RequestOptions options) resolver;

  _FakeAdapter(this.resolver);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = resolver(options);
    return ResponseBody.fromString(
      data is String ? data as String : jsonEncode(data),
      200,
      headers: {Headers.contentTypeHeader: ['application/json']},
    );
  }
}

void main() {
  test('searchSongs should parse YouTube song payload', () async {
    final dio = Dio();
    dio.httpClientAdapter = _FakeAdapter((options) {
      if (options.path.endsWith('/api/search')) {
        return {
          'songs': [
            {
              'id': 'yt:dQw4w9WgXcQ',
              'title': 'Never Gonna Give You Up',
              'artist': 'Rick Astley',
              'sourceType': 'youtube',
              'sourceId': 'dQw4w9WgXcQ',
              'saved': false,
            }
          ]
        };
      }
      return {};
    });

    final service = MuslyBackendService(dio: dio);
    final result = await service.searchSongs('http://localhost:8788', 'Never gonna give you up');

    expect(result.songs.length, 1);
    expect(result.songs.first.id, 'yt:dQw4w9WgXcQ');
    expect(result.songs.first.isYouTube, true);
  });

  test('resolveStreamUrl sends sourceType for Soulseek tracks', () async {
    Map<String, dynamic>? sentBody;
    final dio = Dio();
    dio.httpClientAdapter = _FakeAdapter((options) {
      if (options.path.endsWith('/api/stream')) {
        sentBody = Map<String, dynamic>.from(options.data as Map);
        return {
          'streamUrl': '/api/stream/soulseek/abc123def456',
          'expiresAt': '2026-12-18T16:00:00Z',
        };
      }
      return {};
    });

    final service = MuslyBackendService(dio: dio);
    final url = await service.resolveStreamUrl(
      'http://localhost:8788',
      'abc123def456',
      title: 'Rare Track',
      artist: 'Indie Artist',
      sourceType: 'soulseek',
    );

    expect(sentBody?['videoId'], 'abc123def456');
    expect(sentBody?['sourceType'], 'soulseek');
    expect(url, 'http://localhost:8788/api/stream/soulseek/abc123def456');
  });

  test('getRecommendationPlaylists parses ListenBrainz playlists', () async {
    final dio = Dio();
    dio.httpClientAdapter = _FakeAdapter((options) {
      if (options.path.endsWith('/api/recommendations/playlists')) {
        return {
          'playlists': [
            {
              'playlistId': 'lb:weekly_exploration',
              'title': 'Weekly Exploration',
              'description': 'Fresh picks',
              'provider': 'listenbrainz',
              'thumbnailUrl': 'https://coverartarchive.org/release/rel-1/front-250',
            }
          ]
        };
      }
      return {};
    });

    final service = MuslyBackendService(dio: dio);
    final playlists = await service.getRecommendationPlaylists(
      'http://localhost:8788',
      provider: 'listenbrainz',
    );

    expect(playlists.length, 1);
    expect(playlists.first.playlistId, 'lb:weekly_exploration');
    expect(playlists.first.title, 'Weekly Exploration');
    expect(playlists.first.provider, 'listenbrainz');
    expect(playlists.first.thumbnailUrl,
        'https://coverartarchive.org/release/rel-1/front-250');
  });
}
