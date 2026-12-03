import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soundify/core/constants/api_endpoints.dart';
import 'package:soundify/core/network/api_client.dart';
import 'package:soundify/core/network/api_exceptions.dart';
import 'package:soundify/core/storage/secure_storage_service.dart';
import 'package:soundify/models/track_model.dart';
import 'package:soundify/providers/auth_provider.dart';
import 'package:soundify/providers/music_provider.dart';
import 'package:soundify/services/security_service.dart';

class _MemorySecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> _map = {};

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      _map.remove(key);
    } else {
      _map[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      _map[key];

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      _map.remove(key);
}

class _FakeSecurityService extends Fake implements SecurityService {
  bool authResult = true;

  @override
  Future<DeviceSecurityStatus> checkDeviceSecurity() async {
    return DeviceSecurityStatus(
      isRooted: false,
      isEmulator: false,
      canUseBiometrics: true,
      availableBiometrics: [],
    );
  }

  @override
  Future<bool> authenticateWithBiometrics({
    String reason = '',
  }) async =>
      authResult;
}

class _MockApiClient extends Fake implements ApiClient {
  Future<Response> Function(String path, Map<String, dynamic>? query)? onGet;
  Future<Response> Function(String path, dynamic data)? onPost;
  Future<Response> Function(String path, dynamic data)? onPatch;
  Future<Response> Function(String path)? onDelete;

  @override
  void Function()? onSessionExpired;

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return onGet!(path, queryParameters);
  }

  @override
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return onPost!(path, data);
  }

  @override
  Future<Response> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return onPatch!(path, data);
  }

  @override
  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return onDelete!(path);
  }
}

Response _ok(String path, dynamic data, {int statusCode = 200}) {
  return Response(
    requestOptions: RequestOptions(path: path),
    statusCode: statusCode,
    data: data,
  );
}

void main() {
  group('AuthProvider Tests', () {
    late _MockApiClient apiClient;
    late SecureStorageService storage;
    late _FakeSecurityService security;
    late AuthProvider auth;

    setUp(() {
      apiClient = _MockApiClient();
      storage = SecureStorageService(storage: _MemorySecureStorage());
      security = _FakeSecurityService();
      auth = AuthProvider(
        apiClient: apiClient,
        secureStorageService: storage,
        securityService: security,
      );
    });

    test('login success saves tokens, email, and updates currentUser', () async {
      apiClient.onPost = (path, data) async {
        expect(path, equals(ApiEndpoints.login));
        return _ok(path, {
          'access': 'acc_token',
          'refresh': 'ref_token',
          'user': {
            'id': 1,
            'username': 'sadra',
            'email': 'sadra@example.com',
            'display_name': 'Sadra',
          },
        });
      };

      final ok = await auth.login(
        email: 'sadra@example.com',
        password: 'password123',
      );

      expect(ok, isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.currentUser?.username, equals('sadra'));
      expect(await storage.getAccessToken(), equals('acc_token'));
      expect(await storage.getSavedUserEmail(), equals('sadra@example.com'));
    });

    test('login failure captures errorMessage and lastErrorCode', () async {
      apiClient.onPost = (path, data) async {
        throw ApiException(
          message: 'حساب کاربری شما هنوز فعال نشده است.',
          code: 'account_not_verified',
          statusCode: 401,
        );
      };

      final ok = await auth.login(
        email: 'unverified@example.com',
        password: 'password123',
      );

      expect(ok, isFalse);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.lastErrorCode, equals('account_not_verified'));
      expect(auth.errorMessage, contains('فعال نشده'));
    });

    test('logout clears tokens and resets currentUser', () async {
      await storage.saveTokens(access: 'a', refresh: 'r');
      apiClient.onPost = (path, data) async => _ok(path, {});

      await auth.logout();

      expect(auth.isAuthenticated, isFalse);
      expect(await storage.getAccessToken(), isNull);
    });

    test('checkInitialAuth requires biometric when enabled and preserves token on cancel', () async {
      await storage.saveTokens(access: 'acc_token', refresh: 'ref_token');
      await storage.setBiometricEnabled(true);
      security.authResult = false;

      var userMeCalled = false;
      apiClient.onGet = (path, query) async {
        userMeCalled = true;
        return _ok(path, {});
      };

      final ok = await auth.checkInitialAuth();

      expect(ok, isFalse);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.isBiometricEnabled, isTrue);
      expect(userMeCalled, isFalse);
      expect(await storage.getAccessToken(), equals('acc_token'));
    });

    test('checkInitialAuth succeeds when biometric passes and loads user profile', () async {
      await storage.saveTokens(access: 'acc_token', refresh: 'ref_token');
      await storage.setBiometricEnabled(true);
      security.authResult = true;

      apiClient.onGet = (path, query) async {
        expect(path, equals(ApiEndpoints.userMe));
        return _ok(path, {
          'id': 1,
          'username': 'sadra',
          'email': 'sadra@example.com',
          'display_name': 'Sadra',
        });
      };

      final ok = await auth.checkInitialAuth();

      expect(ok, isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.currentUser?.username, equals('sadra'));
    });
  });

  group('MusicProvider Tests', () {
    late _MockApiClient apiClient;
    late MusicProvider music;

    setUp(() {
      apiClient = _MockApiClient();
      music = MusicProvider(apiClient: apiClient);
    });

    test('fetchHomeData loads featured, allTracks, and pagination flag', () async {
      apiClient.onGet = (path, query) async {
        if (path == ApiEndpoints.tracksFeatured) {
          return _ok(path, {
            'count': 1,
            'next': null,
            'results': [
              {
                'id': 'F1',
                'title': 'Paradise',
                'artist': 'Coldplay',
                'duration': 279,
                'stream_url': 'https://example.com/f1',
              },
            ],
          });
        }
        if (path == ApiEndpoints.tracks) {
          return _ok(path, {
            'count': 50,
            'next': 'https://soundify.easyfound.ir/api/v1/tracks?page=2',
            'results': [
              {
                'id': 'T1',
                'title': 'Yellow',
                'artist': 'Coldplay',
                'duration': 267,
                'stream_url': 'https://example.com/t1',
              },
            ],
          });
        }
        return _ok(path, {'count': 0, 'next': null, 'results': []});
      };

      await music.fetchHomeData();

      expect(music.featuredTracks.length, equals(1));
      expect(music.allTracks.length, equals(1));
      expect(music.hasMoreTracks, isTrue);
      expect(music.homeError, isNull);
    });

    test('toggleFavorite performs optimistic update and reverts on error', () async {
      final track = TrackModel(
        id: 'T1',
        title: 'Yellow',
        artist: 'Coldplay',
        duration: 267,
        streamUrl: 'https://example.com/t1',
      );

      apiClient.onPost = (path, data) async {
        throw ApiException(message: 'خطا', statusCode: 500);
      };

      await music.toggleFavorite(track);

      // Should have reverted back to not-favorite after API failure
      expect(music.isFavorite('T1'), isFalse);
      expect(music.favoriteTracks, isEmpty);
      expect(music.actionError, equals('خطا'));
    });

    test('createPlaylist, updatePlaylist, and deletePlaylist update state', () async {
      apiClient.onPost = (path, data) async => _ok(
            path,
            {'id': 10, 'name': 'Gym', 'track_count': 0, 'is_public': true},
            statusCode: 201,
          );
      apiClient.onPatch = (path, data) async => _ok(
            path,
            {'id': 10, 'name': 'Workout', 'track_count': 0, 'is_public': true},
          );
      apiClient.onDelete = (path) async => _ok(path, null, statusCode: 204);

      final created = await music.createPlaylist(name: 'Gym', isPublic: true);
      expect(created?.id, equals(10));
      expect(music.playlists.length, equals(1));

      final updated = await music.updatePlaylist(id: 10, name: 'Workout');
      expect(updated, isTrue);
      expect(music.playlists.first.name, equals('Workout'));

      final deleted = await music.deletePlaylist(10);
      expect(deleted, isTrue);
      expect(music.playlists, isEmpty);
    });
  });
}
