import 'package:flutter/foundation.dart';
import '../models/song.dart';
import '../services/musly_backend_service.dart';

class RecommendationsProvider extends ChangeNotifier {
  final MuslyBackendService _backendService = MuslyBackendService();

  List<MoodSection> _sections = [];
  bool _loading = false;
  String? _error;
  bool _initialized = false;

  // Featured playlists on home page
  List<MoodPlaylist> _featuredPlaylists = [];
  bool _loadingFeatured = false;
  String? _featuredError;
  bool _featuredInitialized = false;

  // ListenBrainz recommendation playlists on home page
  List<MoodPlaylist> _listenBrainzPlaylists = [];
  bool _loadingListenBrainz = false;
  String? _listenBrainzError;
  bool _listenBrainzInitialized = false;

  // Mood playlists state (when drilling into a category)
  List<MoodPlaylist> _moodPlaylists = [];
  bool _loadingPlaylists = false;
  String? _playlistsError;

  // Playlist songs state (when viewing songs inside a playlist)
  List<Song> _playlistSongs = [];
  bool _loadingSongs = false;
  String? _songsError;

  List<MoodSection> get sections => _sections;
  bool get loading => _loading;
  String? get error => _error;
  bool get initialized => _initialized;
  bool get hasData => _sections.isNotEmpty;

  List<MoodPlaylist> get featuredPlaylists => _featuredPlaylists;
  bool get loadingFeatured => _loadingFeatured;
  String? get featuredError => _featuredError;
  bool get featuredInitialized => _featuredInitialized;
  bool get hasFeaturedData => _featuredPlaylists.isNotEmpty;

  List<MoodPlaylist> get listenBrainzPlaylists => _listenBrainzPlaylists;
  bool get loadingListenBrainz => _loadingListenBrainz;
  String? get listenBrainzError => _listenBrainzError;
  bool get listenBrainzInitialized => _listenBrainzInitialized;
  bool get hasListenBrainzData => _listenBrainzPlaylists.isNotEmpty;

  List<MoodPlaylist> get moodPlaylists => _moodPlaylists;
  bool get loadingPlaylists => _loadingPlaylists;
  String? get playlistsError => _playlistsError;

  List<Song> get playlistSongs => _playlistSongs;
  bool get loadingSongs => _loadingSongs;
  String? get songsError => _songsError;

  Future<void> loadFeaturedPlaylists(String baseUrl) async {
    if (_loadingFeatured) return;

    _loadingFeatured = true;
    _featuredError = null;
    notifyListeners();

    try {
      _featuredPlaylists = await _backendService.getFeaturedPlaylists(baseUrl);
      _featuredInitialized = true;
    } catch (e) {
      _featuredError = e.toString();
      debugPrint('Failed to load featured playlists: $e');
    } finally {
      _loadingFeatured = false;
      notifyListeners();
    }
  }

  Future<void> loadListenBrainzPlaylists(String baseUrl) async {
    if (_loadingListenBrainz) return;

    _loadingListenBrainz = true;
    _listenBrainzError = null;
    notifyListeners();

    try {
      _listenBrainzPlaylists = await _backendService.getRecommendationPlaylists(
        baseUrl,
        provider: 'listenbrainz',
      );
      _listenBrainzInitialized = true;
    } catch (e) {
      _listenBrainzError = e.toString();
      debugPrint('Failed to load ListenBrainz playlists: $e');
    } finally {
      _loadingListenBrainz = false;
      notifyListeners();
    }
  }

  Future<void> refreshListenBrainzPlaylists(String baseUrl) async {
    if (_loadingListenBrainz) return;

    _loadingListenBrainz = true;
    _listenBrainzError = null;
    notifyListeners();

    try {
      _listenBrainzPlaylists = await _backendService.refreshRecommendations(
        baseUrl,
        provider: 'listenbrainz',
      );
      _listenBrainzInitialized = true;
    } catch (e) {
      _listenBrainzError = e.toString();
      debugPrint('Failed to refresh ListenBrainz playlists: $e');
    } finally {
      _loadingListenBrainz = false;
      notifyListeners();
    }
  }

  Future<void> loadMoodCategories(String baseUrl) async {
    if (_loading) return;

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _sections = await _backendService.getMoodCategories(baseUrl);
      _initialized = true;
    } catch (e) {
      _error = e.toString();
      debugPrint('Failed to load mood categories: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoodPlaylists(String baseUrl, String params) async {
    if (_loadingPlaylists) return;

    _loadingPlaylists = true;
    _playlistsError = null;
    _moodPlaylists = [];
    notifyListeners();

    try {
      _moodPlaylists = await _backendService.getMoodPlaylists(baseUrl, params);
    } catch (e) {
      _playlistsError = e.toString();
      debugPrint('Failed to load mood playlists: $e');
    } finally {
      _loadingPlaylists = false;
      notifyListeners();
    }
  }

  Future<void> loadPlaylistSongs(
    String baseUrl,
    String playlistId, {
    int limit = 50,
  }) async {
    if (_loadingSongs) return;

    _loadingSongs = true;
    _songsError = null;
    _playlistSongs = [];
    notifyListeners();

    try {
      _playlistSongs = await _backendService.getPlaylistSongs(
        baseUrl,
        playlistId,
        limit: limit,
      );
    } catch (e) {
      _songsError = e.toString();
      debugPrint('Failed to load playlist songs: $e');
    } finally {
      _loadingSongs = false;
      notifyListeners();
    }
  }

  void clearPlaylists() {
    _moodPlaylists = [];
    _playlistsError = null;
    notifyListeners();
  }

  void clearSongs() {
    _playlistSongs = [];
    _songsError = null;
    notifyListeners();
  }

  void reset() {
    _sections = [];
    _loading = false;
    _error = null;
    _initialized = false;
    _featuredPlaylists = [];
    _loadingFeatured = false;
    _featuredError = null;
    _featuredInitialized = false;
    _listenBrainzPlaylists = [];
    _loadingListenBrainz = false;
    _listenBrainzError = null;
    _listenBrainzInitialized = false;
    _moodPlaylists = [];
    _loadingPlaylists = false;
    _playlistsError = null;
    _playlistSongs = [];
    _loadingSongs = false;
    _songsError = null;
    notifyListeners();
  }
}
