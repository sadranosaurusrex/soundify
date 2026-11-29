import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:soundify/core/constants/api_endpoints.dart';
import 'package:soundify/core/constants/app_colors.dart';
import 'package:soundify/core/network/api_client.dart';
import 'package:soundify/core/network/api_exceptions.dart';
import 'package:soundify/core/storage/secure_storage_service.dart';
import 'package:soundify/core/theme/app_theme.dart';
import 'package:soundify/core/utils/debounce.dart';

class _FakeSecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> _store = {};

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
      _store.remove(key);
    } else {
      _store[key] = value;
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
  }) async {
    return _store[key];
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _store.remove(key);
  }

  @override
  Future<void> deleteAll({
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _store.clear();
  }
}

class _FakeHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> recordedRequests = [];

  _FakeHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recordedRequests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> data, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  group('ApiEndpoints & AppTheme Tests', () {
    test('trackStream builds the full stream URL with track ID', () {
      expect(
        ApiEndpoints.trackStream('T-123'),
        equals('https://soundify.easyfound.ir/api/v1/tracks/T-123/stream'),
      );
    });

    test('darkTheme configures dark brightness and Spotify primary green', () {
      final theme = AppTheme.darkTheme;
      expect(theme.brightness, equals(Brightness.dark));
      expect(theme.scaffoldBackgroundColor, equals(AppColors.background));
      expect(theme.colorScheme.primary, equals(AppColors.primary));
    });
  });

  group('Debounce Tests', () {
    testWidgets('executes action only after delay has passed', (tester) async {
      final debounce = Debounce(duration: const Duration(milliseconds: 500));
      var callCount = 0;

      debounce.run(() => callCount++);
      await tester.pump(const Duration(milliseconds: 400));
      expect(callCount, equals(0));

      await tester.pump(const Duration(milliseconds: 100));
      expect(callCount, equals(1));

      debounce.dispose();
    });

    testWidgets('cancels previous timer on rapid calls and runs only last', (tester) async {
      final debounce = Debounce(duration: const Duration(milliseconds: 500));
      String? lastQuery;
      var callCount = 0;

      debounce.run(() {
        callCount++;
        lastQuery = 'ا';
      });
      await tester.pump(const Duration(milliseconds: 200));

      debounce.run(() {
        callCount++;
        lastQuery = 'ابی';
      });
      await tester.pump(const Duration(milliseconds: 400));
      expect(callCount, equals(0));

      await tester.pump(const Duration(milliseconds: 100));
      expect(callCount, equals(1));
      expect(lastQuery, equals('ابی'));

      debounce.dispose();
    });

    testWidgets('cancel prevents pending action from executing', (tester) async {
      final debounce = Debounce(duration: const Duration(milliseconds: 500));
      var called = false;

      debounce.run(() => called = true);
      await tester.pump(const Duration(milliseconds: 200));
      debounce.cancel();

      await tester.pump(const Duration(seconds: 1));
      expect(called, isFalse);
    });
  });

  group('SecureStorageService Tests', () {
    late _FakeSecureStorage fakeStorage;
    late SecureStorageService service;

    setUp(() {
      fakeStorage = _FakeSecureStorage();
      service = SecureStorageService(storage: fakeStorage);
      SharedPreferences.setMockInitialValues({});
    });

    test('saveTokens and clearTokens manage access & refresh tokens', () async {
      await service.saveTokens(access: 'acc_1', refresh: 'ref_1');
      expect(await service.getAccessToken(), equals('acc_1'));
      expect(await service.getRefreshToken(), equals('ref_1'));

      await service.clearTokens();
      expect(await service.getAccessToken(), isNull);
      expect(await service.getRefreshToken(), isNull);
    });

    test('biometric and onboarding flags default to false and persist', () async {
      expect(await service.isBiometricEnabled(), isFalse);
      await service.setBiometricEnabled(true);
      expect(await service.isBiometricEnabled(), isTrue);

      expect(await service.hasSeenOnboarding(), isFalse);
      await service.setOnboardingSeen(true);
      expect(await service.hasSeenOnboarding(), isTrue);
    });
  });

  group('ApiException Tests', () {
    test('maps Soundify error envelope codes to Persian messages', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/auth/login'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/auth/login'),
          statusCode: 401,
          data: {
            'error': {
              'code': 'account_not_verified',
              'message': 'Account not verified',
            },
          },
        ),
      );

      final ex = ApiException.fromDioException(e);
      expect(ex.code, equals('account_not_verified'));
      expect(ex.statusCode, equals(401));
      expect(ex.message, contains('فعال نشده'));
    });

    test('maps connectionError and timeouts cleanly', () {
      final connErr = ApiException.fromDioException(
        DioException(
          requestOptions: RequestOptions(path: '/tracks'),
          type: DioExceptionType.connectionError,
        ),
      );
      expect(connErr.message, contains('اینترنت'));

      final timeoutErr = ApiException.fromDioException(
        DioException(
          requestOptions: RequestOptions(path: '/tracks'),
          type: DioExceptionType.receiveTimeout,
        ),
      );
      expect(timeoutErr.message, contains('مهلت اتصال'));
    });
  });

  group('ApiClient Interceptor Tests', () {
    late SecureStorageService storage;

    setUp(() {
      storage = SecureStorageService(storage: _FakeSecureStorage());
    });

    test('attaches User-Agent and Bearer token to outgoing requests', () async {
      await storage.saveTokens(access: 'token_abc', refresh: 'ref_abc');

      final mainDio = Dio(
        BaseOptions(
          baseUrl: ApiEndpoints.baseUrl,
          headers: Map<String, dynamic>.from(ApiClient.defaultHeaders),
        ),
      );
      final adapter = _FakeHttpAdapter((options) async {
        return _jsonBody({'ok': true}, 200);
      });
      mainDio.httpClientAdapter = adapter;

      final client = ApiClient(
        secureStorageService: storage,
        dioInstance: mainDio,
      );

      final res = await client.get('/tracks');
      expect(res.statusCode, equals(200));
      expect(
        adapter.recordedRequests.single.headers['Authorization'],
        equals('Bearer token_abc'),
      );
      expect(
        adapter.recordedRequests.single.headers['User-Agent'],
        equals('SoundifyApp/1.0 (Flutter; Android)'),
      );
    });

    test('refreshes expired token on 401 and retries original request', () async {
      await storage.saveTokens(access: 'old_access', refresh: 'old_refresh');

      final mainDio = Dio(
        BaseOptions(
          baseUrl: ApiEndpoints.baseUrl,
          headers: Map<String, dynamic>.from(ApiClient.defaultHeaders),
        ),
      );
      final refreshDio = Dio(
        BaseOptions(
          baseUrl: ApiEndpoints.baseUrl,
          headers: Map<String, dynamic>.from(ApiClient.defaultHeaders),
        ),
      );

      var attempt = 0;
      mainDio.httpClientAdapter = _FakeHttpAdapter((options) async {
        attempt++;
        if (attempt == 1) {
          return _jsonBody({'detail': 'expired'}, 401);
        }
        expect(options.headers['Authorization'], equals('Bearer new_access'));
        return _jsonBody({'items': []}, 200);
      });

      final refreshAdapter = _FakeHttpAdapter((options) async {
        expect(options.path, equals(ApiEndpoints.tokenRefresh));
        expect(
          options.headers['User-Agent'],
          equals('SoundifyApp/1.0 (Flutter; Android)'),
        );
        return _jsonBody({'access': 'new_access', 'refresh': 'new_refresh'}, 200);
      });
      refreshDio.httpClientAdapter = refreshAdapter;

      final client = ApiClient(
        secureStorageService: storage,
        dioInstance: mainDio,
        refreshDioInstance: refreshDio,
      );

      final res = await client.get('/users/me');
      expect(res.statusCode, equals(200));
      expect(attempt, equals(2));
      expect(await storage.getAccessToken(), equals('new_access'));
      expect(await storage.getRefreshToken(), equals('new_refresh'));
    });

    test('clears tokens and invokes onSessionExpired when refresh fails', () async {
      await storage.saveTokens(access: 'old_access', refresh: 'bad_refresh');
      var sessionExpiredCalled = false;

      final mainDio = Dio(BaseOptions(baseUrl: ApiEndpoints.baseUrl));
      final refreshDio = Dio(BaseOptions(baseUrl: ApiEndpoints.baseUrl));

      mainDio.httpClientAdapter = _FakeHttpAdapter(
        (_) async => _jsonBody({'detail': 'expired'}, 401),
      );
      refreshDio.httpClientAdapter = _FakeHttpAdapter(
        (_) async => _jsonBody({'detail': 'invalid refresh'}, 401),
      );

      final client = ApiClient(
        secureStorageService: storage,
        dioInstance: mainDio,
        refreshDioInstance: refreshDio,
        onSessionExpired: () => sessionExpiredCalled = true,
      );

      await expectLater(client.get('/users/me'), throwsA(isA<ApiException>()));
      expect(sessionExpiredCalled, isTrue);
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.getRefreshToken(), isNull);
    });
  });
}
