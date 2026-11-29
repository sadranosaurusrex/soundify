import 'package:flutter_test/flutter_test.dart';
import 'package:soundify/models/paginated_response.dart';
import 'package:soundify/models/playlist_model.dart';
import 'package:soundify/models/track_model.dart';
import 'package:soundify/models/user_model.dart';

void main() {
  group('UserModel Tests', () {
    test('fromJson parses valid JSON and nullable fields correctly', () {
      final json = {
        'id': 1.0,
        'username': 'student01',
        'email': 'student@example.com',
        'display_name': null,
        'avatar_url': 'https://example.com/avatar.png',
      };

      final user = UserModel.fromJson(json);

      expect(user.id, equals(1));
      expect(user.username, equals('student01'));
      expect(user.email, equals('student@example.com'));
      expect(user.displayName, isNull);
      expect(user.avatarUrl, equals('https://example.com/avatar.png'));
      expect(user.isVerified, isTrue);
    });

    test('copyWith updates only provided fields and preserves others', () {
      final user = UserModel(
        id: 1,
        username: 'student01',
        email: 'student@example.com',
        displayName: 'Old Name',
      );

      final updated = user.copyWith(displayName: 'New Name');

      expect(updated.displayName, equals('New Name'));
      expect(updated.username, equals('student01'));
      expect(updated.email, equals('student@example.com'));
    });

    test('toJson serializes all fields accurately', () {
      final user = UserModel(
        id: 7,
        username: 'ali',
        email: 'ali@example.com',
        displayName: 'Ali',
        isVerified: false,
      );

      final map = user.toJson();

      expect(map['id'], equals(7));
      expect(map['username'], equals('ali'));
      expect(map['display_name'], equals('Ali'));
      expect(map['is_verified'], isFalse);
    });
  });

  group('TrackModel Tests', () {
    test('fromJson parses real server response and double duration safely', () {
      final json = {
        'id': 'BVVEUN627BS7VL4K2JU2E2JJYQ3GMMMK',
        'title': 'Ye Mardi',
        'artist': 'Ebi',
        'album': 'Jane Javani',
        'cover_url': 'https://lh3.googleusercontent.com/sample.jpg',
        'duration': 214.0,
        'stream_url':
            'https://soundify.easyfound.ir/api/v1/tracks/BVVEUN627BS7VL4K2JU2E2JJYQ3GMMMK/stream/',
        'position': 3.0,
      };

      final track = TrackModel.fromJson(json);

      expect(track.id, equals('BVVEUN627BS7VL4K2JU2E2JJYQ3GMMMK'));
      expect(track.title, equals('Ye Mardi'));
      expect(track.artist, equals('Ebi'));
      expect(track.duration, equals(214));
      expect(track.isFavorite, isFalse);
      expect(track.position, equals(3));
    });

    test('formattedDuration converts seconds to mm:ss properly', () {
      final track1 = TrackModel(
        id: '1',
        title: 'A',
        artist: 'B',
        duration: 214,
        streamUrl: '',
      );
      final track2 = TrackModel(
        id: '2',
        title: 'C',
        artist: 'D',
        duration: 65,
        streamUrl: '',
      );

      expect(track1.formattedDuration, equals('03:34'));
      expect(track2.formattedDuration, equals('01:05'));
    });

    test('toJson omits position when null and includes it when set', () {
      final normalTrack = TrackModel(
        id: '1',
        title: 'A',
        artist: 'B',
        duration: 120,
        streamUrl: 'https://example.com/s',
      );
      final playlistTrack = normalTrack.copyWith(position: 2);

      expect(normalTrack.toJson().containsKey('position'), isFalse);
      expect(playlistTrack.toJson()['position'], equals(2));
    });
  });

  group('PlaylistModel Tests', () {
    test('fromJson handles summary response when tracks key is absent', () {
      final json = {
        'id': 1.0,
        'name': 'Road Trip',
        'track_count': 5,
      };

      final playlist = PlaylistModel.fromJson(json);

      expect(playlist.id, equals(1));
      expect(playlist.name, equals('Road Trip'));
      expect(playlist.trackCount, equals(5));
      expect(playlist.tracks, isEmpty);
    });

    test('fromJson parses nested tracks and infers trackCount when omitted', () {
      final json = {
        'id': 2,
        'name': 'Study',
        'tracks': [
          {
            'id': 'T1',
            'title': 'Song A',
            'artist': 'X',
            'duration': 100,
            'stream_url': '',
            'position': 0,
          },
        ],
      };

      final playlist = PlaylistModel.fromJson(json);

      expect(playlist.tracks.length, equals(1));
      expect(playlist.tracks.first.title, equals('Song A'));
      expect(playlist.tracks.first.position, equals(0));
      expect(playlist.trackCount, equals(1));
    });
  });

  group('PaginatedResponse Tests', () {
    test('fromJson parses count, next, results correctly with TrackModel', () {
      final json = {
        'count': 588.0,
        'next': 'https://soundify.easyfound.ir/api/v1/tracks/?page=2',
        'previous': null,
        'results': [
          {
            'id': 'AAA111',
            'title': 'Dokhtar Irooni',
            'artist': 'Dariush',
            'duration': 240,
            'stream_url': 'https://example.com/stream/1',
          },
          {
            'id': 'BBB222',
            'title': 'Ey Iran',
            'artist': 'Various',
            'duration': 185,
            'stream_url': 'https://example.com/stream/2',
          },
        ],
      };

      final page = PaginatedResponse.fromJson(
        json,
        (item) => TrackModel.fromJson(item),
      );

      expect(page.count, equals(588));
      expect(page.hasMore, isTrue);
      expect(page.results.length, equals(2));
      expect(page.results[0].id, equals('AAA111'));
      expect(page.results[1].artist, equals('Various'));
    });

    test('hasMore is false when next is null and handles empty results', () {
      final json = {
        'count': 0,
        'next': null,
        'previous': null,
        'results': [],
      };

      final page = PaginatedResponse.fromJson(
        json,
        (item) => TrackModel.fromJson(item),
      );

      expect(page.count, equals(0));
      expect(page.hasMore, isFalse);
      expect(page.results, isEmpty);
    });
  });
}
