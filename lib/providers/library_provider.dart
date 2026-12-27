import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/audio_handler.dart';
import '../services/local_music_service.dart';
import '../services/services.dart';
import '../widgets/common/album_artwork.dart';

class LibraryProvider extends ChangeNotifier implements AndroidAutoLibraryDelegate {
  final SubsonicService _subsonicService;
  final MuslyAudioHandler _audioHandler;
  final MuslyBackendService _muslyBackendService;

  bool _localOnlyMode = false;
  bool _serverOfflineMode = false;
  bool _mergeLocalLibrary = false;
  LocalMusicService? _localMusicService;
  final LibraryDatabaseService _db = LibraryDatabaseService();
  final Set<String> _savedYouTubeKeys = {};

  List<Artist> _artists = [];
  List<Album> _recentAlbums = [];
  List<Album> _frequentAlbums = [];
  List<Album> _newestAlbums = [];
  List<Album> _randomAlbums = [];
  List<Playlist> _playlists = [];
  List<Song> _randomSongs = [];
  List<String> _genres = [];
  List<Genre> _richGenres = [];
  SearchResult? _starred;

  List<Album> _cachedAllAlbums = [];
  List<Song> _cachedAllSongs = [];
  List<Playlist> _cachedPlaylists = [];
  DateTime? _lastCacheUpdate;

  bool _isLoading = false;
  bool _isBackgroundSyncing = false;
  Future<void>? _syncFuture;
  CancelToken? _activeSearchCancelToken;
  bool _isInitialized = false;
  String? _error;

  static const String _playlistsCacheKey = 'cached_playlists';
  static const String _artistsCacheKey = 'cached_artists';
  static const String _lastUpdateKey = 'last_cache_update';

  LibraryProvider(
    this._subsonicService,
    this._audioHandler, {
    MuslyBackendService? muslyBackendService,
  }) : _muslyBackendService = muslyBackendService ?? MuslyBackendService();

  SubsonicService get subsonicService => _subsonicService;
  MuslyBackendService get muslyBackendService => _muslyBackendService;
  bool get isLocalOnlyMode => _localOnlyMode;
  bool get isServerOfflineMode => _serverOfflineMode;
  bool get mergeLocalLibrary => _mergeLocalLibrary;
  List<Album> get recentAlbums => _recentAlbums;
  List<Album> get frequentAlbums => _frequentAlbums;
  List<Album> get newestAlbums => _newestAlbums;
  List<Album> get randomAlbums => _randomAlbums;
  List<Playlist> get playlists => _playlists;
  List<Song> get randomSongs => _randomSongs;
  List<String> get genres => _genres;
  List<Genre> get richGenres => _richGenres;
  SearchResult? get starred => _starred;
  bool get isLoading => _isLoading;
  bool get isBackgroundSyncing => _isBackgroundSyncing;
  bool get isInitialized => _isInitialized;
  String? get error => _error;

  void setLocalMusicService(
    LocalMusicService service, {
    bool mergeWithServer = false,
  }) {
    _localMusicService?.removeListener(_onLocalMusicServiceChanged);
    _localMusicService = service;
    _localOnlyMode = !mergeWithServer;
    _mergeLocalLibrary = mergeWithServer;
    _isInitialized = false;
    service.addListener(_onLocalMusicServiceChanged);
    if (mergeWithServer) {
      _onLocalMusicServiceChanged();
    }
  }

  void _onLocalMusicServiceChanged() {
    if (_localMusicService == null || _localMusicService!.isScanning) return;

    if (_localOnlyMode) {
      _cachedAllSongs = List.from(_localMusicService!.songs);
      _cachedAllAlbums = List.from(_localMusicService!.albums);
      _artists = List.from(_localMusicService!.artists);
      _randomSongs = _cachedAllSongs.take(50).toList();
      _recentAlbums = _cachedAllAlbums.take(20).toList();
      _isInitialized = true;
      _isLoading = false;
      notifyListeners();
    } else if (_mergeLocalLibrary) {
      notifyListeners();
    }
  }

  void setMergeLocalLibrary(bool enabled) {
    if (_mergeLocalLibrary == enabled) return;
    _mergeLocalLibrary = enabled;
    notifyListeners();
  }

  void setLocalOnlyMode(bool enabled) {
    if (!enabled && _localOnlyMode) {
      _localMusicService?.removeListener(_onLocalMusicServiceChanged);
      _localMusicService = null;
      _cachedAllSongs = [];
      _cachedAllAlbums = [];
      _artists = [];
      _randomSongs = [];
      _recentAlbums = [];
      _playlists = [];
      _cachedPlaylists = [];
    }
    _localOnlyMode = enabled;
    _isInitialized = false;
    notifyListeners();
  }

  void setServerOfflineMode(bool offline) {
    _serverOfflineMode = offline;
  }

  List<Album>? _mergedAlbumsCache;
  List<Song>? _mergedSongsCache;
  List<Artist>? _mergedArtistsCache;

  void _invalidateMergedCache() {
    _mergedAlbumsCache = null;
    _mergedSongsCache = null;
    _mergedArtistsCache = null;
  }

  @override
  void notifyListeners() {
    _invalidateMergedCache();
    super.notifyListeners();
  }

  @override
  String getCoverArtUrl(String? coverArt) {
    return _subsonicService.getCoverArtUrl(coverArt, size: 600);
  }

  @override
  List<Album> get cachedAllAlbums {
    if (!_mergeLocalLibrary ||
        _localMusicService == null ||
        _localMusicService!.isEmpty) {
      return _cachedAllAlbums;
    }
    if (_mergedAlbumsCache != null) return _mergedAlbumsCache!;
    final localAlbums = _localMusicService!.albums;
    final serverIds = _cachedAllAlbums.map((album) => album.id).toSet();
    _mergedAlbumsCache = [
      ..._cachedAllAlbums,
      ...localAlbums.where((album) => !serverIds.contains(album.id)),
    ];
    return _mergedAlbumsCache!;
  }

  @override
  List<Song> get cachedAllSongs {
    if (!_mergeLocalLibrary ||
        _localMusicService == null ||
        _localMusicService!.isEmpty) {
      return _cachedAllSongs;
    }
    if (_mergedSongsCache != null) return _mergedSongsCache!;
    final localSongs = _localMusicService!.songs;
    final serverIds = _cachedAllSongs.map((song) => song.id).toSet();
    _mergedSongsCache = [
      ..._cachedAllSongs,
      ...localSongs.where((song) => !serverIds.contains(song.id)),
    ];
    return _mergedSongsCache!;
  }

  @override
  List<Artist> get artists {
    if (!_mergeLocalLibrary ||
        _localMusicService == null ||
        _localMusicService!.isEmpty) {
      return _artists;
    }
    if (_mergedArtistsCache != null) return _mergedArtistsCache!;
    final localArtists = _localMusicService!.artists;
    final serverIds = _artists.map((artist) => artist.id).toSet();
    _mergedArtistsCache = [
      ..._artists,
      ...localArtists.where((artist) => !serverIds.contains(artist.id)),
    ];
    return _mergedArtistsCache!;
  }

  Future<void> initialize() async {
    if (_isInitialized) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      if (_localOnlyMode && _localMusicService != null) {
        _cachedAllSongs = List.from(_localMusicService!.songs);
        _cachedAllAlbums = List.from(_localMusicService!.albums);
        _artists = List.from(_localMusicService!.artists);
        _randomSongs = _cachedAllSongs.take(50).toList();
        _recentAlbums = _cachedAllAlbums.take(20).toList();
        _isInitialized = true;
        _isLoading = false;
        notifyListeners();
        return;
      }

      await _loadCachedData(loadFullLibrary: true);

      if (_recentAlbums.isEmpty && _cachedAllAlbums.isNotEmpty) {
        _recentAlbums = _cachedAllAlbums.take(20).toList();
      }
      if (_randomSongs.isEmpty && _cachedAllSongs.isNotEmpty) {
        _randomSongs = _cachedAllSongs.take(50).toList();
      }
      if (_playlists.isEmpty && _cachedPlaylists.isNotEmpty) {
        _playlists = _cachedPlaylists;
      }

      _audioHandler.notifyAutoChildrenChanged();

      if (!_serverOfflineMode) {
        try {
          await Future.wait([
            loadRecentAlbums(),
            loadRandomSongs(),
            loadPlaylists(),
            loadArtists(),
          ]).timeout(
            const Duration(seconds: 5),
            onTimeout: () => throw TimeoutException('Server not responding'),
          );
        } catch (_) {}
      }

      _isInitialized = true;
      _preloadCoverArt();
      _scheduleBackgroundRefresh();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> ensureLibraryLoaded() async {
    if (_localOnlyMode && _localMusicService != null) {
      _cachedAllSongs = List.from(_localMusicService!.songs);
      _cachedAllAlbums = List.from(_localMusicService!.albums);
      _artists = List.from(_localMusicService!.artists);
      _randomSongs = _cachedAllSongs.take(50).toList();
      _recentAlbums = _cachedAllAlbums.take(20).toList();
      notifyListeners();
      return;
    }

    if (_subsonicService.isYoutube || _serverOfflineMode) return;

    if (_cachedAllAlbums.isNotEmpty && _cachedAllSongs.isNotEmpty) return;

    if (_isBackgroundSyncing && _syncFuture != null) {
      await _syncFuture;
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      await _loadCachedData(loadFullLibrary: true);

      if (_cachedAllAlbums.isEmpty || _cachedAllSongs.isEmpty) {
        _syncFuture = _refreshAllDataInBackground();
        await _syncFuture;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadCachedData({bool loadFullLibrary = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final playlistsJson = prefs.getString(_playlistsCacheKey);
      if (playlistsJson != null) {
        final List<dynamic> playlistsList = json.decode(playlistsJson);
        _cachedPlaylists = playlistsList
            .map((playlistMap) =>
                Playlist.fromJson(playlistMap as Map<String, dynamic>))
            .toList();
        _playlists = _cachedPlaylists;
      }

      if (_subsonicService.isYoutube) {
        _cachedAllAlbums = [];
        _cachedAllSongs = await _db.getAllSongs();
        _cachedPlaylists = await _subsonicService.getPlaylists();
        _playlists = _cachedPlaylists;

        final songMap = {for (final song in _cachedAllSongs) song.id: song};
        for (final playlist in _playlists) {
          if (playlist.songs != null) {
            for (final song in playlist.songs!) {
              songMap[song.id] = song;
            }
          }
        }
        _cachedAllSongs = songMap.values.toList();

        final artistMap = <String, int>{};
        for (final song in _cachedAllSongs) {
          if (song.artist != null &&
              song.artist!.isNotEmpty &&
              song.artist != 'Unknown') {
            artistMap[song.artist!] = (artistMap[song.artist!] ?? 0) + 1;
          }
        }
        _artists = artistMap.keys
            .map((name) => Artist(id: 'yt-$name', name: name))
            .toList();

        if (_randomSongs.isEmpty && _cachedAllSongs.isNotEmpty) {
          _randomSongs = _cachedAllSongs.take(50).toList();
        } else if (_cachedAllSongs.isEmpty) {
          Future.microtask(() => loadRandomSongs());
        }
        return;
      }

      final artistsJson = prefs.getString(_artistsCacheKey);
      if (artistsJson != null) {
        final List<dynamic> artistsList = json.decode(artistsJson);
        _artists = artistsList
            .map((artistMap) =>
                Artist.fromJson(artistMap as Map<String, dynamic>))
            .toList();
      }

      if (loadFullLibrary) {
        try {
          _cachedAllAlbums = await _db.getAllAlbums();
          _cachedAllSongs = await _db.getAllSongs();
        } catch (_) {}
      }

      final lastUpdate = prefs.getInt(_lastUpdateKey);
      if (lastUpdate != null) {
        _lastCacheUpdate = DateTime.fromMillisecondsSinceEpoch(lastUpdate);
      }
    } catch (_) {}
  }

  void _scheduleBackgroundRefresh() {
    if (_subsonicService.isYoutube || _serverOfflineMode || _localOnlyMode) return;

    final isLibraryEmpty = _cachedAllAlbums.isEmpty || _cachedAllSongs.isEmpty;
    final shouldRefresh = isLibraryEmpty ||
        _lastCacheUpdate == null ||
        DateTime.now().difference(_lastCacheUpdate!) > const Duration(hours: 6);

    if (shouldRefresh) {
      Future.delayed(const Duration(seconds: 2), () {
        if (!_isBackgroundSyncing) {
          _syncFuture = _refreshAllDataInBackground();
        }
      });
    }
  }

  Future<void> _refreshAllDataInBackground() async {
    if (_subsonicService.isYoutube || _serverOfflineMode || _localOnlyMode) return;
    if (_isBackgroundSyncing) {
      if (_syncFuture != null) await _syncFuture;
      return;
    }

    _isBackgroundSyncing = true;
    try {
      const pageSize = 500;
      int offset = 0;
      final List<Album> allAlbums = [];
      final seenSongIds = <String>{};

      while (true) {
        final page = await _subsonicService.getAlbumList(
          type: 'alphabeticalByName',
          size: pageSize,
          offset: offset,
        );
        if (page.isEmpty) break;
        allAlbums.addAll(page);
        await _db.insertAlbumsBatch(page);
        if (page.length < pageSize) break;
        offset += pageSize;
      }

      // Immediately publish albums and prune removed server albums
      if (allAlbums.isNotEmpty) {
        await _db.pruneServerAlbumsNotIn(allAlbums.map((a) => a.id).toSet());
        _cachedAllAlbums = List.from(allAlbums);
        notifyListeners();
      }

      if (_subsonicService.isJellyfin) {
        try {
          final allSongs = await _subsonicService.getAllSongs();
          for (final song in allSongs) {
            seenSongIds.add(song.id);
          }
          await _db.insertSongsBatch(allSongs);
          _cachedAllSongs = allSongs;
          notifyListeners();
        } catch (_) {}
      }

      if (seenSongIds.isEmpty) {
        final sourceAlbums =
            allAlbums.isNotEmpty ? allAlbums : await _db.getAllAlbums();
        const albumBatchSize = 50;
        const concurrency = 6;
        for (int batchOffset = 0;
            batchOffset < sourceAlbums.length;
            batchOffset += albumBatchSize) {
          final batchEnd = (batchOffset + albumBatchSize < sourceAlbums.length)
              ? batchOffset + albumBatchSize
              : sourceAlbums.length;
          final albums = sourceAlbums.sublist(batchOffset, batchEnd);
          for (int i = 0; i < albums.length; i += concurrency) {
            final end = (i + concurrency < albums.length)
                ? i + concurrency
                : albums.length;
            final chunk = albums.sublist(i, end);
            final results = await Future.wait(
              chunk.map((album) async {
                try {
                  return await _subsonicService.getAlbumSongs(album.id);
                } catch (_) {
                  return <Song>[];
                }
              }),
            );
            final batchSongs = <Song>[];
            for (final albumSongs in results) {
              for (final song in albumSongs) {
                if (seenSongIds.add(song.id)) {
                  batchSongs.add(song);
                }
              }
            }
            if (batchSongs.isNotEmpty) {
              await _db.insertSongsBatch(batchSongs);
            }
          }
          final currentDbSongs = await _db.getAllSongs();
          if (currentDbSongs.isNotEmpty) {
            _cachedAllSongs = currentDbSongs;
            notifyListeners();
          }
        }
      }

      if (seenSongIds.isNotEmpty) {
        await _db.pruneServerSongsNotIn(seenSongIds);
      }

      _cachedAllAlbums = allAlbums.isNotEmpty
          ? allAlbums
          : await _db.getAllAlbums();
      _cachedAllSongs = await _db.getAllSongs();
      _lastCacheUpdate = DateTime.now();

      await _saveCachedData();
      notifyListeners();
    } catch (e) {
      debugPrint('[LibraryProvider] _refreshAllDataInBackground error: $e');
    } finally {
      _isBackgroundSyncing = false;
      _syncFuture = null;
    }
  }

  Future<void> _saveCachedData() async {
    try {
      if (!_subsonicService.isYoutube) {
        await _db.insertAlbumsBatch(_cachedAllAlbums);
        await _db.insertSongsBatch(_cachedAllSongs);
      }

      final prefs = await SharedPreferences.getInstance();
      final playlistsJson = json.encode(
        _cachedPlaylists.map((playlist) => playlist.toJson()).toList(),
      );
      await prefs.setString(_playlistsCacheKey, playlistsJson);

      if (!_subsonicService.isYoutube && _artists.isNotEmpty) {
        final artistsJson = json.encode(
          _artists.map((artist) => artist.toJson()).toList(),
        );
        await prefs.setString(_artistsCacheKey, artistsJson);
      }

      await prefs.setInt(
        _lastUpdateKey,
        _lastCacheUpdate?.millisecondsSinceEpoch ??
            DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {}
  }

  void _preloadCoverArt() {
    Future.microtask(() async {
      final allAlbums = [..._recentAlbums, ..._randomAlbums];
      for (final album in allAlbums.take(20)) {
        if (album.coverArt != null) {
          try {
            final url = _subsonicService.getCoverArtUrl(
              album.coverArt,
              size: 300,
            );
            if (url.isNotEmpty) {
              _subsonicService.getCoverArtUrl(album.coverArt, size: 300);
            }
          } catch (_) {}
        }
      }
    });
  }

  Future<void> refresh() async {
    _isInitialized = false;
    _lastCacheUpdate = null;
    _artists = [];
    _cachedAllAlbums = [];
    _cachedAllSongs = [];
    _recentAlbums = [];
    _frequentAlbums = [];
    _newestAlbums = [];
    _randomAlbums = [];
    _playlists = [];
    _cachedPlaylists = [];
    _randomSongs = [];
    _richGenres = [];
    _genres = [];
    _starred = null;
    ImageUrlCache.clear();
    try {
      if (!_subsonicService.isYoutube) {
        await _db.clearServerData();
      }
    } catch (_) {}
    notifyListeners();
    await initialize();

    if (!_serverOfflineMode && !_localOnlyMode && !_subsonicService.isYoutube) {
      _syncFuture = _refreshAllDataInBackground();
      await _syncFuture;
    }
  }

  Future<void> loadArtists() async {
    if (_serverOfflineMode) return;
    try {
      _artists = await _subsonicService.getArtists();
      notifyListeners();
      _audioHandler
          .notifyAutoChildrenChanged([MuslyAudioHandler.mediaIdArtists]);
      _saveCachedData();
    } catch (_) {}
  }

  Future<void> loadRecentAlbums() async {
    if (_serverOfflineMode) return;
    try {
      final fetched = await _subsonicService.getAlbumList(
        type: 'recent',
        size: 20,
      );
      if (fetched.isNotEmpty) {
        _recentAlbums = fetched;
      }
      notifyListeners();
      _audioHandler
          .notifyAutoChildrenChanged([MuslyAudioHandler.mediaIdAlbums]);
    } catch (_) {}
  }

  Future<void> loadFrequentAlbums() async {
    if (_serverOfflineMode) return;
    try {
      _frequentAlbums = await _subsonicService.getAlbumList(
        type: 'frequent',
        size: 20,
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadNewestAlbums() async {
    if (_serverOfflineMode) return;
    try {
      _newestAlbums = await _subsonicService.getAlbumList(
        type: 'newest',
        size: 20,
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadRandomAlbums() async {
    if (_serverOfflineMode) return;
    try {
      _randomAlbums = await _subsonicService.getAlbumList(
        type: 'random',
        size: 20,
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadPlaylists() async {
    if (_serverOfflineMode) return;
    try {
      final newPlaylists = await _subsonicService.getPlaylists();
      final List<Playlist> mergedPlaylists = [];

      for (final newPlaylist in newPlaylists) {
        final cachedIndex = _cachedPlaylists.indexWhere(
          (playlist) => playlist.id == newPlaylist.id,
        );
        if (cachedIndex != -1) {
          final cached = _cachedPlaylists[cachedIndex];
          final effectiveCoverArt = (newPlaylist.coverArt != null &&
                  newPlaylist.coverArt!.isNotEmpty)
              ? newPlaylist.coverArt
              : cached.coverArt;
          if (cached.songs != null && cached.songs!.isNotEmpty) {
            mergedPlaylists.add(newPlaylist.copyWith(
              songs: cached.songs,
              coverArt: effectiveCoverArt,
            ));
            continue;
          }
          if (effectiveCoverArt != newPlaylist.coverArt) {
            mergedPlaylists
                .add(newPlaylist.copyWith(coverArt: effectiveCoverArt));
            continue;
          }
        }
        mergedPlaylists.add(newPlaylist);
      }

      _playlists = mergedPlaylists;
      _cachedPlaylists = _playlists;
      _saveCachedData();
      notifyListeners();
      _audioHandler
          .notifyAutoChildrenChanged([MuslyAudioHandler.mediaIdPlaylists]);
    } catch (_) {
      if (_playlists.isEmpty && _cachedPlaylists.isNotEmpty) {
        _playlists = _cachedPlaylists;
        notifyListeners();
      }
    }
  }

  Future<void> loadRandomSongs() async {
    if (_serverOfflineMode) return;
    try {
      final songs = await _subsonicService.getRandomSongs(size: 50);
      _randomSongs = songs;
      if (_subsonicService.isYoutube && songs.isNotEmpty) {
        final existingMap = {for (final song in _cachedAllSongs) song.id: song};
        for (final song in songs) {
          existingMap[song.id] = song;
        }
        _cachedAllSongs = existingMap.values.toList();

        final artistMap = <String, int>{};
        for (final song in _cachedAllSongs) {
          if (song.artist != null &&
              song.artist!.isNotEmpty &&
              song.artist != 'Unknown') {
            artistMap[song.artist!] = (artistMap[song.artist!] ?? 0) + 1;
          }
        }
        _artists = artistMap.keys
            .map((name) => Artist(id: 'yt-$name', name: name))
            .toList();
      }
      notifyListeners();
      _audioHandler
          .notifyAutoChildrenChanged([MuslyAudioHandler.mediaIdRecent]);
    } catch (_) {}
  }

  Future<void> loadGenres() async {
    if (_serverOfflineMode) return;
    try {
      _richGenres = await _subsonicService.getGenres();
      _genres = _richGenres.map((genre) => genre.value).toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadStarred() async {
    if (_serverOfflineMode) return;
    try {
      _starred = await _subsonicService.getStarred();
      notifyListeners();
    } catch (_) {}
  }

  Future<List<Album>> getArtistAlbums(String artistId) async {
    if (_localOnlyMode && _localMusicService != null) {
      return _localMusicService!.getAlbumsByArtist(artistId);
    }
    try {
      return await _subsonicService.getArtistAlbums(artistId);
    } catch (_) {
      return [];
    }
  }

  Future<List<Song>> getAlbumSongs(String albumId) async {
    if (_localOnlyMode && _localMusicService != null) {
      return _localMusicService!.getSongsByAlbum(albumId);
    }
    try {
      return await _subsonicService.getAlbumSongs(albumId);
    } catch (_) {
      return [];
    }
  }

  @override
  Future<Playlist> getPlaylist(String playlistId) async {
    if (_serverOfflineMode) {
      final cached = _playlists.firstWhere(
        (playlist) => playlist.id == playlistId,
        orElse: () => _cachedPlaylists.firstWhere(
          (playlist) => playlist.id == playlistId,
          orElse: () => throw Exception('Playlist not available offline'),
        ),
      );
      return cached;
    }

    try {
      var playlist = await _subsonicService.getPlaylist(playlistId);
      final index = _playlists.indexWhere((p) => p.id == playlistId);
      if (index != -1) {
        if ((playlist.coverArt == null || playlist.coverArt!.isEmpty) &&
            _playlists[index].coverArt != null &&
            _playlists[index].coverArt!.isNotEmpty) {
          playlist = playlist.copyWith(coverArt: _playlists[index].coverArt);
        }
        _playlists[index] = playlist;
      } else {
        _playlists.add(playlist);
      }

      _cachedPlaylists = List.from(_playlists);
      _saveCachedData();
      notifyListeners();
      return playlist;
    } catch (e) {
      final cachedPlaylist = _playlists.firstWhere(
        (playlist) => playlist.id == playlistId,
        orElse: () => throw e,
      );

      if (cachedPlaylist.songs != null && cachedPlaylist.songs!.isNotEmpty) {
        return cachedPlaylist;
      }

      rethrow;
    }
  }

  Future<void> createPlaylist(String name, {List<String>? songIds}) async {
    await _subsonicService.createPlaylist(name: name, songIds: songIds);
    await loadPlaylists();
  }

  Future<Playlist> importPlaylistFromPreview({
    required PlaylistImportPreview preview,
    String? customName,
    void Function(int current, int total, String status)? onProgress,
  }) async {
    final playlist = await PlaylistImportService().importFromPreview(
      preview,
      customName: customName,
      onProgress: onProgress,
    );
    await loadPlaylists();
    return playlist;
  }

  Future<Playlist> importPlaylistFromUrl({
    required String urlOrId,
    String? customName,
    void Function(int current, int total, String status)? onProgress,
  }) async {
    final playlist = await PlaylistImportService().importFromUrl(
      urlOrId,
      customName: customName,
      onProgress: onProgress,
    );
    await loadPlaylists();
    return playlist;
  }

  Future<void> deletePlaylist(String playlistId) async {
    _playlists.removeWhere((p) => p.id == playlistId);
    _cachedPlaylists.removeWhere((p) => p.id == playlistId);
    _saveCachedData();
    notifyListeners();
    _audioHandler
        .notifyAutoChildrenChanged([MuslyAudioHandler.mediaIdPlaylists]);
    try {
      await _db.deletePlaylist(playlistId);
      await _subsonicService.deletePlaylist(playlistId);
    } finally {
      await loadPlaylists();
    }
  }


  Future<void> addSongToPlaylist(String playlistId, String songId) async {
    await _subsonicService.updatePlaylist(
      playlistId: playlistId,
      songIdsToAdd: [songId],
    );
  }

  @override
  Future<SearchResult> search(String query) async {
    if (_localOnlyMode || _serverOfflineMode) {
      return _searchLocal(query);
    }

    _activeSearchCancelToken?.cancel('superseded by newer search');
    final cancelToken = CancelToken();
    _activeSearchCancelToken = cancelToken;

    final bridgeUrl = _bridgeBaseUrl();
    final subsonicFuture = _subsonicService.search(query);
    Future<SearchResult>? bridgeFuture;
    if (bridgeUrl != null && bridgeUrl.isNotEmpty) {
      bridgeFuture = _muslyBackendService
          .searchSongs(bridgeUrl, query, cancelToken: cancelToken)
          .catchError((Object e) {
        if (e is DioException && e.type == DioExceptionType.cancel) {
          return SearchResult(artists: const [], albums: const [], songs: const []);
        }
        debugPrint('Bridge search failed: $e');
        return SearchResult(artists: const [], albums: const [], songs: const []);
      });
    }

    final subsonicResult = await subsonicFuture;
    if (bridgeFuture == null) {
      return subsonicResult;
    }

    final bridgeResult = await bridgeFuture;
    final mergedSongs = <Song>[];
    final seen = <String>{};

    for (final song in subsonicResult.songs) {
      if (seen.add(song.id)) {
        mergedSongs.add(song);
      }
    }

    for (final song in bridgeResult.songs) {
      if (seen.add(song.id)) {
        mergedSongs.add(song);
      }
    }

    return SearchResult(
      artists: subsonicResult.artists,
      albums: subsonicResult.albums,
      songs: mergedSongs,
    );
  }

  Future<void> cacheSongLocally(Song song) async {
    await cacheSongsLocally([song]);
  }

  Future<void> cacheSongsLocally(List<Song> songs) async {
    final newSongs = songs.where((s) => !_cachedAllSongs.any((c) => c.id == s.id)).toList();
    if (newSongs.isNotEmpty) {
      _cachedAllSongs.addAll(newSongs);
      if (!_subsonicService.isYoutube) {
        await _db.insertSongsBatch(newSongs);
      }
      notifyListeners();
    }
  }

  SearchResult _searchLocal(String query) {
    final lowerQuery = query.toLowerCase();
    final songs = _cachedAllSongs
        .where(
          (song) =>
              song.title.toLowerCase().contains(lowerQuery) ||
              (song.artist?.toLowerCase().contains(lowerQuery) ?? false) ||
              (song.album?.toLowerCase().contains(lowerQuery) ?? false),
        )
        .take(50)
        .toList();
    final artists = _artists
        .where((artist) => artist.name.toLowerCase().contains(lowerQuery))
        .take(20)
        .toList();
    final albums = _cachedAllAlbums
        .where(
          (album) =>
              album.name.toLowerCase().contains(lowerQuery) ||
              (album.artist?.toLowerCase().contains(lowerQuery) ?? false),
        )
        .take(20)
        .toList();
    return SearchResult(songs: songs, artists: artists, albums: albums);
  }

  Future<void> star({String? songId, String? albumId, String? artistId}) async {
    await _subsonicService.star(
      id: songId,
      albumId: albumId,
      artistId: artistId,
    );
    await loadStarred();
  }

  Future<void> unstar({
    String? songId,
    String? albumId,
    String? artistId,
  }) async {
    await _subsonicService.unstar(
      id: songId,
      albumId: albumId,
      artistId: artistId,
    );
    await loadStarred();
  }

  @override
  Future<List<Song>> getSongsByGenre(String genre) async {
    try {
      return await _subsonicService.getSongsByGenre(genre);
    } catch (_) {
      return [];
    }
  }

  Future<List<Album>> getAlbumsByGenre(String genre) async {
    try {
      return await _subsonicService.getAlbumsByGenre(genre);
    } catch (_) {
      return [];
    }
  }

  Future<List<Song>> getAllSongs() async {
    try {
      final allArtists = await _subsonicService.getArtists();
      final List<Song> allSongs = [];

      for (final artist in allArtists) {
        try {
          final artistAlbums =
              await _subsonicService.getArtistAlbums(artist.id);
          for (final album in artistAlbums) {
            try {
              final songs = await _subsonicService.getAlbumSongs(album.id);
              allSongs.addAll(songs);
            } catch (_) {}
          }
        } catch (_) {}
      }

      return allSongs;
    } catch (_) {
      return [];
    }
  }

  Future<List<Album>> getAllAlbums() async {
    try {
      final allArtists = await _subsonicService.getArtists();
      final List<Album> allAlbums = [];

      for (final artist in allArtists) {
        try {
          final artistAlbums =
              await _subsonicService.getArtistAlbums(artist.id);
          allAlbums.addAll(artistAlbums);
        } catch (_) {}
      }

      return allAlbums;
    } catch (_) {
      return [];
    }
  }

  String? _bridgeBaseUrl() => _subsonicService.bridgeUrl;

  Future<Map<String, DateTime>> getSongsAddedDates() async {
    final bridgeUrl = _bridgeBaseUrl();
    if (bridgeUrl == null) return {};
    return _muslyBackendService.getSongsAddedDates(bridgeUrl);
  }

  Future<String> duplicatePlaylist(String playlistId) async {
    final playlist = await getPlaylist(playlistId);
    final songIds =
        playlist.songs?.map((s) => s.id).toList() ?? const <String>[];

    final base = playlist.name;
    String candidate = '$base (Copy)';
    int copyNumber = 2;
    while (_playlists.any(
      (p) => p.name.toLowerCase() == candidate.toLowerCase(),
    )) {
      candidate = '$base (Copy $copyNumber)';
      copyNumber++;
    }

    await createPlaylist(candidate, songIds: songIds);
    return candidate;
  }

  Future<int> deletePlaylistWithSongs(String playlistId) async {
    final playlist = await getPlaylist(playlistId);
    final songIds =
        playlist.songs?.map((s) => s.id).toList() ?? const <String>[];

    await deletePlaylist(playlistId);

    int removed = 0;
    final bridgeUrl = _bridgeBaseUrl();
    if (bridgeUrl != null && songIds.isNotEmpty) {
      final result =
          await _muslyBackendService.deleteSongsBatch(bridgeUrl, songIds);
      removed = result.deleted;
      final removedIds =
          songIds.where((id) => !result.failedIds.contains(id)).toSet();
      if (result.deleted > 0 && removedIds.isNotEmpty) {
        _cachedAllSongs = _cachedAllSongs
            .where((s) => !removedIds.contains(s.id))
            .toList();
        _randomSongs =
            _randomSongs.where((s) => !removedIds.contains(s.id)).toList();
        await _db.deleteSongs(removedIds.toList());
        await _saveCachedData();
        notifyListeners();
      }
    }

    return removed;
  }

  Future<int> deleteAlbum(String albumId) async {
    final songs = await getAlbumSongs(albumId);
    final songIds = songs.map((s) => s.id).toList();
    final bridgeUrl = _bridgeBaseUrl();
    if (bridgeUrl == null || songIds.isEmpty) {
      throw Exception(
        'Album cannot be deleted: bridge unavailable or album has no songs',
      );
    }

    final result =
        await _muslyBackendService.deleteSongsBatch(bridgeUrl, songIds);
    if (result.deleted == 0) {
      throw Exception('No songs could be deleted');
    }

    final removedIds =
        songIds.where((id) => !result.failedIds.contains(id)).toSet();
    if (result.deleted > 0 && removedIds.isNotEmpty) {
      _cachedAllSongs = _cachedAllSongs
          .where((s) => !removedIds.contains(s.id))
          .toList();
      _randomSongs =
          _randomSongs.where((s) => !removedIds.contains(s.id)).toList();
      _recentAlbums = _recentAlbums.where((a) => a.id != albumId).toList();
      _cachedAllAlbums =
          _cachedAllAlbums.where((a) => a.id != albumId).toList();
      await _db.deleteSongs(removedIds.toList());
      await _db.deleteAlbum(albumId);
      await _saveCachedData();
      notifyListeners();
    }

    return result.deleted;
  }

  Future<void> removeSongLocally(String songId) async {
    _cachedAllSongs = _cachedAllSongs.where((s) => s.id != songId).toList();
    _randomSongs = _randomSongs.where((s) => s.id != songId).toList();
    await _db.deleteSong(songId);
    await _saveCachedData();
    notifyListeners();
  }

  Future<void> deleteSong(String songId) async {
    final bridgeUrl = _bridgeBaseUrl();
    if (bridgeUrl == null || bridgeUrl.isEmpty) {
      throw Exception('Bridge URL unavailable for delete action');
    }
    final removed = await _muslyBackendService.deleteSong(
      bridgeUrl,
      '',
      songId: songId,
    );
    if (!removed) {
      throw Exception('Song is not currently saved in the bridge state');
    }
    await removeSongLocally(songId);
  }

  String? _youtubeKeyFromSong(Song song) {
    final sourceId = song.sourceId ??
        (song.id.startsWith('yt:')
            ? song.id.substring(3)
            : (song.id.startsWith('slsk:') ? song.id.substring(5) : null));
    if (sourceId == null || sourceId.isEmpty) {
      return null;
    }
    return sourceId;
  }

  bool isYouTubeSavedInLibraryByKey(String key) {
    if (_savedYouTubeKeys.contains(key)) {
      return true;
    }
    return _cachedAllSongs.any((song) {
      final songKey = _youtubeKeyFromSong(song);
      return songKey == key;
    });
  }

  void updateYouTubeSavedState(String sourceId, bool saved) {
    if (saved) {
      _savedYouTubeKeys.add(sourceId);
    } else {
      _savedYouTubeKeys.remove(sourceId);
    }

    Song patch(Song song) {
      final songSourceId = _youtubeKeyFromSong(song);
      if (songSourceId != sourceId) {
        return song;
      }
      if (song.saved == saved) {
        return song;
      }
      return song.copyWith(saved: saved);
    }

    _cachedAllSongs = _cachedAllSongs.map(patch).toList();
    _randomSongs = _randomSongs.map(patch).toList();
    _starred = _starred == null
        ? null
        : SearchResult(
            artists: _starred!.artists,
            albums: _starred!.albums,
            songs: _starred!.songs.map(patch).toList(),
          );

    notifyListeners();
  }

  Future<void> refreshAllSongsCache() async {
    if (_localOnlyMode && _localMusicService != null) {
      _cachedAllSongs = List.from(_localMusicService!.songs);
      _randomSongs = _cachedAllSongs.take(50).toList();
      notifyListeners();
      return;
    }

    final fetchedSongs = await getAllSongs();
    if (fetchedSongs.isEmpty && _cachedAllSongs.isNotEmpty) {
      return;
    }

    final dedupedById = <String, Song>{};
    for (final song in fetchedSongs) {
      dedupedById[song.id] = song;
    }

    _cachedAllSongs = dedupedById.values.toList();
    _randomSongs = _cachedAllSongs.take(50).toList();
    _lastCacheUpdate = DateTime.now();
    await _saveCachedData();
    notifyListeners();
  }

  @override
  void dispose() {
    _activeSearchCancelToken?.cancel('provider disposed');
    _localMusicService?.removeListener(_onLocalMusicServiceChanged);
    super.dispose();
  }
}
