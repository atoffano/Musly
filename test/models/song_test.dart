import 'package:flutter_test/flutter_test.dart';
import 'package:musly/models/song.dart';

void main() {
  group('Song', () {
    test('should create a Song from JSON', () {
      final json = {
        'id': '123',
        'title': 'Test Song',
        'album': 'Test Album',
        'artist': 'Test Artist',
        'duration': 180,
        'track': 5,
        'sourceType': 'youtube',
        'sourceId': 'dQw4w9WgXcQ',
        'streamUrl': null,
        'saved': true,
      };

      final song = Song.fromJson(json);

      expect(song.id, '123');
      expect(song.title, 'Test Song');
      expect(song.album, 'Test Album');
      expect(song.artist, 'Test Artist');
      expect(song.duration, 180);
      expect(song.track, 5);
      expect(song.sourceType, 'youtube');
      expect(song.sourceId, 'dQw4w9WgXcQ');
      expect(song.saved, true);
    });

    test('should handle missing fields in JSON', () {
      final json = {'id': '123', 'title': 'Test Song'};

      final song = Song.fromJson(json);

      expect(song.id, '123');
      expect(song.title, 'Test Song');
      expect(song.album, isNull);
      expect(song.artist, isNull);
      expect(song.duration, isNull);
      expect(song.created, isNull);
    });

    test('should parse created field from JSON', () {
      final json = {
        'id': '123',
        'title': 'Test Song',
        'created': '2026-03-18T13:37:27.257653751Z',
      };

      final song = Song.fromJson(json);

      expect(song.created, isNotNull);
      expect(song.created!.year, 2026);
      expect(song.created!.month, 3);
      expect(song.created!.day, 18);
    });

    test('should convert Song to JSON', () {
      final song = Song(
        id: '123',
        title: 'Test Song',
        album: 'Test Album',
        artist: 'Test Artist',
        duration: 180,
        track: 5,
        sourceType: 'youtube',
        sourceId: 'dQw4w9WgXcQ',
        saved: true,
      );

      final json = song.toJson();

      expect(json['id'], '123');
      expect(json['title'], 'Test Song');
      expect(json['album'], 'Test Album');
      expect(json['artist'], 'Test Artist');
      expect(json['duration'], 180);
      expect(json['track'], 5);
      expect(json['sourceType'], 'youtube');
      expect(json['sourceId'], 'dQw4w9WgXcQ');
      expect(json['saved'], true);
    });

    test('should parse replayGain values from nested map with numbers or strings', () {
      final json = {
        'id': '123',
        'title': 'Test Song',
        'replayGain': {
          'trackGain': -7.2,
          'albumGain': '-6.5 dB',
          'trackPeak': '0.985000',
          'albumPeak': 1.0,
        },
      };

      final song = Song.fromJson(json);

      expect(song.replayGainTrackGain, -7.2);
      expect(song.replayGainAlbumGain, -6.5);
      expect(song.replayGainTrackPeak, 0.985);
      expect(song.replayGainAlbumPeak, 1.0);
    });

    test('should parse replayGain values from flat fallback keys', () {
      final json = {
        'id': '123',
        'title': 'Test Song',
        'replayGainTrackGain': '-8.1 dB',
        'albumGain': -5.4,
        'rgTrackPeak': 0.95,
      };

      final song = Song.fromJson(json);

      expect(song.replayGainTrackGain, -8.1);
      expect(song.replayGainAlbumGain, -5.4);
      expect(song.replayGainTrackPeak, 0.95);
    });

    test('should detect YouTube source from id prefix', () {
      final song = Song(id: 'yt:dQw4w9WgXcQ', title: 'Test Song');
      expect(song.isYouTube, true);
      expect(song.isSoulseek, false);
      expect(song.isBridgeTrack, true);
    });

    test('should detect Soulseek source from sourceType or id prefix', () {
      final byPrefix = Song(id: 'slsk:abc123def456', title: 'Rare Track');
      expect(byPrefix.isSoulseek, true);
      expect(byPrefix.isYouTube, false);
      expect(byPrefix.isBridgeTrack, true);

      final byType = Song(
        id: 'nav-1',
        title: 'Saved Soulseek Track',
        sourceType: 'soulseek',
        sourceId: 'abc123def456',
      );
      expect(byType.isSoulseek, true);
      expect(byType.isBridgeTrack, true);
    });

    test('should parse bitDepth, samplingRate and detect lossless codecs', () {
      final flac = Song.fromJson({
        'id': 'nav-flac',
        'title': 'Hi-Res Song',
        'suffix': 'flac',
        'bitRate': 2850,
        'bitDepth': 24,
        'samplingRate': 96000,
      });
      expect(flac.bitDepth, 24);
      expect(flac.samplingRate, 96000);
      expect(flac.isLossless, true);
      expect(flac.toJson()['bitDepth'], 24);
      expect(flac.toJson()['samplingRate'], 96000);

      final mp3 = Song.fromJson({
        'id': 'nav-mp3',
        'title': 'Lossy Song',
        'suffix': 'mp3',
        'bitRate': 320,
      });
      expect(mp3.isLossless, false);
      expect(mp3.bitDepth, isNull);
      expect(mp3.samplingRate, isNull);
    });
  });
}