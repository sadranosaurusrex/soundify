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

/// حافظه شبیه‌سازی‌شده در RAM برای تست کردن SecureStorageService بدون نیاز به گوشی واقعی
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
}

/// شبیه‌ساز سرور در تست: به جای اینترنت واقعی، درخواست Dio را در حافظه جواب می‌دهد
class _FakeHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) onFetch;
  final List<RequestOptions> requests = [];

  _FakeHttpAdapter(this.onFetch);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  group('ApiEndpoints Tests', () {
    test('trackStream builds the full stream URL with track ID', () {
      // Arrange
      const trackId = 'T-123';

      // Act
      final url = ApiEndpoints.trackStream(trackId);

      // Assert
      expect(
        url,
        equals('https://soundify.easyfound.ir/api/v1/tracks/T-123/stream'),
      );
    });
  });

  group('AppTheme Tests', () {
    test('darkTheme has dark brightness and dark background', () {
      // Act
      final theme = AppTheme.darkTheme;

      // Assert
      expect(theme.brightness, equals(Brightness.dark));
      expect(theme.scaffoldBackgroundColor, equals(AppColors.darkBackground));
      expect(theme.colorScheme.primary, equals(AppColors.primary));
    });

    test('lightTheme has light brightness and light background', () {
      // Act
      final theme = AppTheme.lightTheme;

      // Assert
      expect(theme.brightness, equals(Brightness.light));
      expect(theme.scaffoldBackgroundColor, equals(AppColors.lightBackground));
      expect(theme.colorScheme.primary, equals(AppColors.primary));
    });
  });

  group('Debounce Tests', () {
    testWidgets('executes action only after delay has passed', (tester) async {
      // Arrange
      final debounce = Debounce(delay: const Duration(milliseconds: 500));
      var callCount = 0;

      // Act
      debounce.run(() => callCount++);

      // قبل از تمام شدن 500ms نباید اجرا شده باشد
      await tester.pump(const Duration(milliseconds: 400));
      expect(callCount, equals(0));

      // با گذشت 100ms باقی‌مانده (جمعاً 500ms)، باید دقیقاً یک بار اجرا شود
      await tester.pump(const Duration(milliseconds: 100));
      expect(callCount, equals(1));

      debounce.dispose();
    });

    testWidgets('cancels previous timer on rapid calls and runs only the last one', (tester) async {
      // Arrange
      final debounce = Debounce(delay: const Duration(milliseconds: 500));
      String? lastQuery;
      var callCount = 0;

      // Act: شبیه‌سازی تایپ سریع کاربر ("ا" -> "اب" -> "ابی")
      debounce.run(() {
        callCount++;
        lastQuery = 'ا';
      });
      await tester.pump(const Duration(milliseconds: 200));

      debounce.run(() {
        callCount++;
        lastQuery = 'اب';
      });
      await tester.pump(const Duration(milliseconds: 200));

      debounce.run(() {
        callCount++;
        lastQuery = 'ابی';
      });

      // تا این لحظه (فقط بعد از آخرین تایپ، 400ms می‌گذرد) هنوز نباید اجرا شود
      await tester.pump(const Duration(milliseconds: 400));
      expect(callCount, equals(0));

      // بعد از 100ms دیگر (500ms از آخرین فراخوانی)، فقط آخرین مورد اجرا می‌شود
      await tester.pump(const Duration(milliseconds: 100));
      expect(callCount, equals(1));
      expect(lastQuery, equals('ابی'));

      debounce.dispose();
    });

    testWidgets('dispose cancels pending timer so action never runs', (tester) async {
      // Arrange
      final debounce = Debounce(delay: const Duration(milliseconds: 500));
      var wasCalled = false;

      // Act
      debounce.run(() => wasCalled = true);
      await tester.pump(const Duration(milliseconds: 200));
      debounce.dispose();

      // حتی اگر زمان زیادی هم بگذرد، نباید اجرا شود
      await tester.pump(const Duration(seconds: 1));

      // Assert
      expect(wasCalled, isFalse);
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

    test('saveTokens stores both tokens and getters retrieve them', () async {
      // Arrange & Act
      await service.saveTokens(
        accessToken: 'access_123',
        refreshToken: 'refresh_456',
      );

      // Assert
      expect(await service.getAccessToken(), equals('access_123'));
      expect(await service.getRefreshToken(), equals('refresh_456'));
    });

    test('clearTokens removes both access and refresh tokens', () async {
      // Arrange
      await service.saveTokens(
        accessToken: 'access_123',
        refreshToken: 'refresh_456',
      );

      // Act
      await service.clearTokens();

      // Assert
      expect(await service.getAccessToken(), isNull);
      expect(await service.getRefreshToken(), isNull);
    });

    test('isBiometricEnabled defaults to false and persists changes', () async {
      // Initial state
      expect(await service.isBiometricEnabled(), isFalse);

      // Enable
      await service.setBiometricEnabled(true);
      expect(await service.isBiometricEnabled(), isTrue);

      // Disable
      await service.setBiometricEnabled(false);
      expect(await service.isBiometricEnabled(), isFalse);
    });

    test('hasSeenOnboarding defaults to false and becomes true after setOnboardingSeen', () async {
      // Initial state
      expect(await service.hasSeenOnboarding(), isFalse);

      // Mark as seen
      await service.setOnboardingSeen();
      expect(await service.hasSeenOnboarding(), isTrue);
    });
  });

  group('ApiException Tests', () {
    // ابزار کمکی برای ساختن DioException جعلی با کد وضعیت و body دلخواه
    DioException makeBadResponse({
      required int statusCode,
      required dynamic data,
    }) {
      return DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          statusCode: statusCode,
          data: data,
        ),
      );
    }

    test('connectionError maps to no-internet message', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.connectionError,
      );
      final ex = ApiException.fromDioException(e);

      expect(ex.message, equals('اتصال به اینترنت برقرار نیست.'));
      expect(ex.statusCode, isNull);
    });

    test('connectionTimeout maps to server not responding message', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.connectionTimeout,
      );
      final ex = ApiException.fromDioException(e);

      expect(ex.message, equals('سرور پاسخگو نیست. لطفاً دوباره تلاش کنید.'));
      expect(ex.statusCode, isNull);
    });

    test('401 with detail field returns server detail message', () {
      final e = makeBadResponse(
        statusCode: 401,
        data: {'detail': 'توکن منقضی شده است'},
      );
      final ex = ApiException.fromDioException(e);

      expect(ex.statusCode, equals(401));
      expect(ex.message, equals('توکن منقضی شده است'));
    });

    test('400 with field-errors list returns first list item', () {
      final e = makeBadResponse(
        statusCode: 400,
        data: {'email': ['این ایمیل قبلاً ثبت شده است.']},
      );
      final ex = ApiException.fromDioException(e);

      expect(ex.statusCode, equals(400));
      expect(ex.message, equals('این ایمیل قبلاً ثبت شده است.'));
    });

    test('500 with empty body falls back to status-code message', () {
      final e = makeBadResponse(statusCode: 500, data: null);
      final ex = ApiException.fromDioException(e);

      expect(ex.statusCode, equals(500));
      expect(ex.message, equals('خطای داخلی سرور. لطفاً بعداً امتحان کنید.'));
    });

    test('cancel type maps to cancel message', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.cancel,
      );
      final ex = ApiException.fromDioException(e);

      expect(ex.message, equals('درخواست لغو شد.'));
    });
  });

  group('ApiClient Tests', () {
    late SecureStorageService storage;
    late Dio dio;
    late ApiClient client;

    Dio createTestDio(_FakeHttpAdapter adapter) {
      return Dio(
        BaseOptions(
          baseUrl: ApiEndpoints.baseUrl,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'User-Agent': 'SoundifyApp/1.0 (Flutter; Android)',
          },
        ),
      )..httpClientAdapter = adapter;
    }

    setUp(() {
      storage = SecureStorageService(storage: _FakeSecureStorage());
    });

    test('injects Bearer token and User-Agent header automatically', () async {
      await storage.saveTokens(accessToken: 'my_jwt', refreshToken: 'my_ref');

      final adapter = _FakeHttpAdapter(
        (options) async => _jsonResponse({'status': 'ok'}, 200),
      );
      dio = createTestDio(adapter);
      client = ApiClient(storage: storage, dio: dio);

      final res = await client.get('/tracks');

      expect(res.statusCode, equals(200));
      expect(adapter.requests.single.headers['Authorization'], equals('Bearer my_jwt'));
      expect(
        adapter.requests.single.headers['User-Agent'],
        equals('SoundifyApp/1.0 (Flutter; Android)'),
      );
    });

    test('refreshes expired token on 401 and retries original request', () async {
      await storage.saveTokens(accessToken: 'old_acc', refreshToken: 'valid_ref');

      var trackCalls = 0;
      final adapter = _FakeHttpAdapter((options) async {
        if (options.path == ApiEndpoints.tokenRefresh) {
          return _jsonResponse({'access': 'new_acc'}, 200);
        }
        trackCalls++;
        if (trackCalls == 1) {
          return _jsonResponse({'detail': 'Token expired'}, 401);
        }
        expect(options.headers['Authorization'], equals('Bearer new_acc'));
        return _jsonResponse({'tracks': []}, 200);
      });

      dio = createTestDio(adapter);
      client = ApiClient(storage: storage, dio: dio);

      final res = await client.get('/tracks');

      expect(res.statusCode, equals(200));
      expect(trackCalls, equals(2));
      expect(await storage.getAccessToken(), equals('new_acc'));
      expect(await storage.getRefreshToken(), equals('valid_ref'));
    });

    test('clears tokens and throws ApiException when refresh fails', () async {
      await storage.saveTokens(accessToken: 'old_acc', refreshToken: 'expired_ref');

      final adapter = _FakeHttpAdapter((options) async {
        if (options.path == ApiEndpoints.tokenRefresh) {
          return _jsonResponse({'detail': 'Refresh expired'}, 401);
        }
        return _jsonResponse({'detail': 'Unauthorized'}, 401);
      });

      dio = createTestDio(adapter);
      client = ApiClient(storage: storage, dio: dio);

      await expectLater(
        client.get('/users/me'),
        throwsA(isA<ApiException>()),
      );
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.getRefreshToken(), isNull);
    });
  });
}
