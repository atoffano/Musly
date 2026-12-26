import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../models/song.dart';
import 'subsonic_service.dart';

Map<String, dynamic> _toMap(dynamic data) {
  if (data == null) return {};
  if (data is Map<String, dynamic>) return data;
  if (data is Map) {
    return data.map((key, value) => MapEntry(key.toString(), value));
  }
  if (data is String) {
    try {
      final decoded = json.decode(data);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {}
  }
  return {};
}

class SaveJobSnapshot {
  final String jobId;
  final String videoId;
  final String status;
  final String? errorCode;
  final String? errorMessage;

  SaveJobSnapshot({
    required this.jobId,
    required this.videoId,
    required this.status,
    this.errorCode,
    this.errorMessage,
  });

  factory SaveJobSnapshot.fromJson(Map<dynamic, dynamic> json) {
    return SaveJobSnapshot(
      jobId: json['jobId']?.toString() ?? '',
      videoId: json['videoId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'failed',
      errorCode: json['errorCode']?.toString(),
      errorMessage: json['errorMessage']?.toString(),
    );
  }
}

class SaveResult {
  final String jobId;
  final String status;
  final bool deduplicated;

  SaveResult({
    required this.jobId,
    required this.status,
    required this.deduplicated,
  });

  factory SaveResult.fromJson(Map<dynamic, dynamic> json) {
    return SaveResult(
      jobId: json['jobId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'failed',
      deduplicated: json['deduplicated'] == true,
    );
  }
}

class BatchDeleteResult {
  final int deleted;
  final int failed;
  final List<String> failedIds;

  BatchDeleteResult({
    required this.deleted,
    required this.failed,
    required this.failedIds,
  });

  factory BatchDeleteResult.fromJson(Map<dynamic, dynamic> json) {
    int asInt(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    final failedIds = <String>[];
    final errors = json['errors'];
    if (errors is List) {
      for (final error in errors) {
        if (error is Map) {
          final songId = error['songId']?.toString();
          if (songId != null && songId.isNotEmpty) {
            failedIds.add(songId);
          }
        }
      }
    }

    return BatchDeleteResult(
      deleted: asInt(json['deleted']),
      failed: asInt(json['failed']),
      failedIds: failedIds,
    );
  }
}

class UserProfile {
  final String displayName;
  final bool hasAvatar;
  final String avatarUrl;
  final String? largeImageUrl;
  final String? imageUrl;

  UserProfile({
    required this.displayName,
    required this.hasAvatar,
    required this.avatarUrl,
    this.largeImageUrl,
    this.imageUrl,
  });

  factory UserProfile.fromJson(Map<dynamic, dynamic> json) {
    return UserProfile(
      displayName: json['displayName']?.toString() ?? 'Aki',
      hasAvatar: json['hasAvatar'] == true,
      avatarUrl: json['avatarUrl']?.toString() ?? '/api/user/avatar',
      largeImageUrl: json['largeImageUrl']?.toString(),
      imageUrl: json['imageUrl']?.toString(),
    );
  }
}

class MuslyBackendService {
  final Dio _dio;
  static MuslyBackendService? _instance;

  factory MuslyBackendService({Dio? dio}) {
    if (dio != null) {
      return MuslyBackendService._internal(dio);
    }
    return _instance ??= MuslyBackendService._internal(Dio());
  }

  MuslyBackendService._internal(Dio dio) : _dio = dio {
    _dio.options.connectTimeout = const Duration(seconds: 30);
    _dio.options.receiveTimeout = const Duration(seconds: 30);
  }

  Future<bool> checkHealth(String baseUrl) async {
    if (baseUrl.isEmpty) return false;
    try {
      final response = await _dio.get(
        '$baseUrl/health',
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<UserProfile?> getUserProfile(String baseUrl) async {
    if (baseUrl.isEmpty) return null;
    try {
      final response = await _dio.get('$baseUrl/api/user/profile');
      return UserProfile.fromJson(_toMap(response.data));
    } catch (_) {
      return null;
    }
  }

  String getUserAvatarUrl(String baseUrl) {
    if (baseUrl.isEmpty) return '';
    return '$baseUrl/api/user/avatar';
  }


  Future<SearchResult> searchSongs(
    String baseUrl,
    String query, {
    String source = 'auto',
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get(
      '$baseUrl/api/search',
      queryParameters: {
        'query': query,
        if (source.isNotEmpty) 'source': source,
      },
      cancelToken: cancelToken,
      options: Options(receiveTimeout: const Duration(seconds: 12)),
    );
    final payload = _toMap(response.data);
    final songsJson = (payload['songs'] as List?) ?? const [];

    final songs = songsJson
        .whereType<Map>()
        .map((raw) => Song.fromJson(_toMap(raw)))
        .toList();

    return SearchResult(artists: const [], albums: const [], songs: songs);
  }

  Future<SearchResult> artistTopSongs(String baseUrl, String browseId) async {
    final response = await _dio.post(
      '$baseUrl/api/artist/top-songs',
      data: {'browseId': browseId},
    );
    final payload = _toMap(response.data);
    final songsJson = (payload['songs'] as List?) ?? const [];
    final songs = songsJson
        .whereType<Map>()
        .map((raw) => Song.fromJson(_toMap(raw)))
        .toList();
    return SearchResult(artists: const [], albums: const [], songs: songs);
  }

  Future<SearchResult> artistDiscography(String baseUrl, String browseId) async {
    final response = await _dio.post(
      '$baseUrl/api/artist/full-discography',
      data: {'browseId': browseId},
    );
    final payload = _toMap(response.data);
    final songsJson = (payload['songs'] as List?) ?? const [];
    final songs = songsJson
        .whereType<Map>()
        .map((raw) => Song.fromJson(_toMap(raw)))
        .toList();
    return SearchResult(artists: const [], albums: const [], songs: songs);
  }

  Future<String> resolveStreamUrl(
    String baseUrl,
    String videoId, {
    String? title,
    String? artist,
    String? album,
    int? duration,
    String? sourceType,
  }) async {
    final isSoulseek =
        sourceType?.toLowerCase() == 'soulseek' || videoId.startsWith('soulseek:');
    final response = await _dio.post(
      '$baseUrl/api/stream',
      data: {
        'videoId': videoId,
        if (title != null) 'title': title,
        if (artist != null) 'artist': artist,
        if (album != null) 'album': album,
        if (duration != null) 'duration': duration,
        if (sourceType != null) 'sourceType': sourceType,
      },
      options: isSoulseek
          ? Options(receiveTimeout: const Duration(seconds: 95))
          : null,
    );
    final payload = _toMap(response.data);
    final rawUrl = payload['streamUrl']?.toString() ?? '';
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    final cleanBase = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final cleanPath = rawUrl.startsWith('/') ? rawUrl : '/$rawUrl';
    return '$cleanBase$cleanPath';
  }

  Future<void> scrobble(
    String baseUrl, {
    String? videoId,
    String? songId,
    String? title,
    String? artist,
    String? album,
    int? duration,
    bool submission = true,
  }) async {
    await _dio.post(
      '$baseUrl/api/scrobble',
      data: {
        if (videoId != null) 'videoId': videoId,
        if (songId != null) 'songId': songId,
        if (title != null) 'title': title,
        if (artist != null) 'artist': artist,
        if (album != null) 'album': album,
        if (duration != null) 'duration': duration,
        'submission': submission,
      },
    );
  }

  Future<SaveResult> saveSong(
    String baseUrl, {
    required String videoId,
    String? title,
    String? artist,
    String? album,
    int? duration,
    String? sourceType,
  }) async {
    final response = await _dio.post(
      '$baseUrl/api/save',
      data: {
        'videoId': videoId,
        if (title != null) 'title': title,
        if (artist != null) 'artist': artist,
        if (album != null) 'album': album,
        if (duration != null) 'duration': duration,
        if (sourceType != null) 'sourceType': sourceType,
      },
    );
    return SaveResult.fromJson(_toMap(response.data));
  }

  Future<SaveJobSnapshot> getJobStatus(String baseUrl, String jobId) async {
    final response = await _dio.get('$baseUrl/api/job/$jobId');
    final payload = _toMap(response.data);
    final job = _toMap(payload['job']);
    return SaveJobSnapshot.fromJson(job);
  }

  Future<bool> deleteSong(
    String baseUrl,
    String videoId, {
    String? songId,
  }) async {
    final response = await _dio.post(
      '$baseUrl/api/delete',
      data: {
        if (videoId.isNotEmpty) 'videoId': videoId,
        if (songId != null && songId.isNotEmpty) 'songId': songId,
      },
    );
    final payload = _toMap(response.data);
    return payload['status']?.toString() == 'removed';
  }

  Future<Map<String, DateTime>> getSongsAddedDates(String baseUrl) async {
    if (baseUrl.isEmpty) return {};
    try {
      final response = await _dio.get('$baseUrl/api/library/songs-added');
      final payload = _toMap(response.data);
      final rawDates = payload['addedDates'];
      if (rawDates is! Map) return {};
      final result = <String, DateTime>{};
      rawDates.forEach((key, value) {
        final date = DateTime.tryParse(value?.toString() ?? '');
        if (date != null) {
          result[key.toString()] = date;
        }
      });
      return result;
    } catch (e) {
      debugPrint('Error fetching songs added dates: $e');
      return {};
    }
  }

  Future<BatchDeleteResult> deleteSongsBatch(
    String baseUrl,
    List<String> songIds,
  ) async {
    if (baseUrl.isEmpty) {
      return BatchDeleteResult(
        deleted: 0,
        failed: songIds.length,
        failedIds: List<String>.from(songIds),
      );
    }
    try {
      final response = await _dio.post(
        '$baseUrl/api/delete/batch',
        data: {'songIds': songIds},
      );
      return BatchDeleteResult.fromJson(_toMap(response.data));
    } catch (e) {
      debugPrint('Error deleting songs batch: $e');
      return BatchDeleteResult(
        deleted: 0,
        failed: songIds.length,
        failedIds: List<String>.from(songIds),
      );
    }
  }

  Future<List<MoodSection>> getMoodCategories(String baseUrl) async {
    final response = await _dio.get('$baseUrl/api/moods');
    final payload = _toMap(response.data);
    final rawSections = payload['sections'];
    if (rawSections is List) {
      return rawSections
          .whereType<Map>()
          .map((raw) => MoodSection.fromJson(_toMap(raw)))
          .toList();
    }
    if (rawSections is Map) {
      final sections = <MoodSection>[];
      rawSections.forEach((key, value) {
        if (value is List) {
          final categories = value
              .whereType<Map>()
              .map((c) => MoodCategory.fromJson(_toMap(c)))
              .where((c) => c.params.isNotEmpty)
              .toList();
          if (categories.isNotEmpty) {
            sections.add(MoodSection(name: key.toString(), categories: categories));
          }
        }
      });
      return sections;
    }
    return const [];
  }

  Future<List<MoodPlaylist>> getMoodPlaylists(
    String baseUrl,
    String params,
  ) async {
    final response = await _dio.get(
      '$baseUrl/api/moods/$params',
    );
    final payload = _toMap(response.data);
    final playlistsJson = (payload['playlists'] as List?) ?? const [];
    return playlistsJson
        .whereType<Map>()
        .map((raw) => MoodPlaylist.fromJson(_toMap(raw)))
        .toList();
  }

  Future<List<MoodPlaylist>> getFeaturedPlaylists(String baseUrl) async {
    final response = await _dio.get('$baseUrl/api/featured-playlists');
    final payload = _toMap(response.data);
    final playlistsJson = (payload['playlists'] as List?) ?? const [];
    return playlistsJson
        .whereType<Map>()
        .map((raw) => MoodPlaylist.fromJson(_toMap(raw)))
        .toList();
  }

  Future<List<MoodPlaylist>> getRecommendationPlaylists(
    String baseUrl, {
    String? provider,
  }) async {
    final response = await _dio.get(
      '$baseUrl/api/recommendations/playlists',
      queryParameters: {
        if (provider != null && provider.isNotEmpty) 'provider': provider,
      },
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    );
    final payload = _toMap(response.data);
    final playlistsJson = (payload['playlists'] as List?) ?? const [];
    return playlistsJson
        .whereType<Map>()
        .map((raw) => MoodPlaylist.fromJson(_toMap(raw)))
        .toList();
  }

  Future<List<MoodPlaylist>> refreshRecommendations(
    String baseUrl, {
    String? provider,
  }) async {
    final response = await _dio.post(
      '$baseUrl/api/recommendations/refresh',
      queryParameters: {
        if (provider != null && provider.isNotEmpty) 'provider': provider,
      },
      options: Options(receiveTimeout: const Duration(seconds: 90)),
    );
    final payload = _toMap(response.data);
    final playlistsJson = (payload['playlists'] as List?) ?? const [];
    return playlistsJson
        .whereType<Map>()
        .map((raw) => MoodPlaylist.fromJson(_toMap(raw)))
        .toList();
  }

  Future<List<Song>> getPlaylistSongs(
    String baseUrl,
    String playlistId, {
    int limit = 50,
  }) async {
    final response = await _dio.post(
      '$baseUrl/api/playlist-songs',
      data: {'playlistId': playlistId, 'limit': limit},
    );
    final payload = _toMap(response.data);
    final songsJson = (payload['songs'] as List?) ?? const [];
    return songsJson
        .whereType<Map>()
        .map((raw) => Song.fromJson(_toMap(raw)))
        .toList();
  }

  Future<String> getLogs(String baseUrl, {int minutes = 10}) async {
    final response = await _dio.get(
      '$baseUrl/api/logs',
      queryParameters: {'minutes': minutes},
    );
    final payload = _toMap(response.data);
    return payload['logs']?.toString() ?? '';
  }

  // =========================================================================
  // Spotify Migration
  // =========================================================================

  Future<Map<String, dynamic>> previewSpotifyDump(
    String baseUrl, {
    List<String> paths = const [],
  }) async {
    final response = await _dio.post(
      '$baseUrl/api/spotify/dump/preview',
      data: {'paths': paths},
    );
    return _toMap(response.data);
  }

  Future<Map<String, dynamic>> startSpotifyDumpMigration(
    String baseUrl, {
    List<String> paths = const [],
    bool importLibrary = true,
    bool importPlaylists = true,
    List<String> selectedPlaylists = const [],
    bool importScrobbles = true,
    bool syncScrobblesListenbrainz = false,
    bool syncScrobblesLastfm = false,
  }) async {
    final response = await _dio.post(
      '$baseUrl/api/spotify/dump/start',
      data: {
        'paths': paths,
        'importLibrary': importLibrary,
        'importPlaylists': importPlaylists,
        'selectedPlaylists': selectedPlaylists,
        'importScrobbles': importScrobbles,
        'syncScrobblesListenbrainz': syncScrobblesListenbrainz,
        'syncScrobblesLastfm': syncScrobblesLastfm,
      },
    );
    return _toMap(response.data);
  }

  Future<Map<String, dynamic>> uploadSpotifyDump(
    String baseUrl,
    FormData formData,
  ) async {
    final response = await _dio.post(
      '$baseUrl/api/spotify/dump/upload',
      data: formData,
    );
    return _toMap(response.data);
  }

  Future<Map<String, dynamic>> addSpotifyDumpSource(
    String baseUrl, {
    required String path,
  }) async {
    final response = await _dio.post(
      '$baseUrl/api/spotify/dump/add-source',
      data: {'path': path},
    );
    return _toMap(response.data);
  }

  Future<Map<String, dynamic>> getSpotifyMigrationStatus(String baseUrl) async {
    final response = await _dio.get('$baseUrl/api/spotify/migration/status');
    return _toMap(response.data);
  }

  Future<Map<String, dynamic>> cancelSpotifyMigration(String baseUrl) async {
    final response = await _dio.post('$baseUrl/api/spotify/migration/cancel');
    return _toMap(response.data);
  }

  Future<Map<String, dynamic>> previewSpotifyPublicUrls(
    String baseUrl,
    String urls,
  ) async {
    final response = await _dio.post(
      '$baseUrl/api/spotify/public/preview',
      data: {'urls': urls},
    );
    return _toMap(response.data);
  }

  Future<Map<String, dynamic>> startSpotifyUrlMigration(
    String baseUrl, {
    required String urls,
    bool starLikedSongs = false,
    bool createPlaylists = true,
    List<String>? likedPlaylistNames,
  }) async {
    final response = await _dio.post(
      '$baseUrl/api/spotify/public/start',
      data: {
        'urls': urls,
        'starLikedSongs': starLikedSongs,
        'createPlaylists': createPlaylists,
        'likedPlaylistNames': likedPlaylistNames ?? const [],
      },
    );
    return _toMap(response.data);
  }
}


class MoodSection {
  final String name;
  final List<MoodCategory> categories;

  MoodSection({required this.name, required this.categories});

  factory MoodSection.fromJson(Map<dynamic, dynamic> json) {
    final cats = (json['categories'] as List?) ?? const [];
    return MoodSection(
      name: json['name']?.toString() ?? '',
      categories: cats
          .whereType<Map>()
          .map((c) => MoodCategory.fromJson(c))
          .toList(),
    );
  }
}

class MoodCategory {
  final String params;
  final String title;

  MoodCategory({required this.params, required this.title});

  factory MoodCategory.fromJson(Map<dynamic, dynamic> json) {
    return MoodCategory(
      params: json['params']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
    );
  }
}

class MoodPlaylist {
  final String playlistId;
  final String title;
  final String? description;
  final String? thumbnailUrl;
  final String? provider;

  MoodPlaylist({
    required this.playlistId,
    required this.title,
    this.description,
    this.thumbnailUrl,
    this.provider,
  });

  factory MoodPlaylist.fromJson(Map<dynamic, dynamic> json) {
    final explicitThumb = json['thumbnailUrl']?.toString();
    String? thumb = (explicitThumb != null && explicitThumb.isNotEmpty)
        ? explicitThumb
        : null;
    if (thumb == null) {
      final thumbs = json['thumbnails'] as List?;
      if (thumbs != null && thumbs.isNotEmpty) {
        final last = thumbs.last;
        if (last is Map) {
          thumb = last['url']?.toString();
        }
      }
    }
    return MoodPlaylist(
      playlistId: json['playlistId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      thumbnailUrl: thumb,
      provider: json['provider']?.toString(),
    );
  }
}


