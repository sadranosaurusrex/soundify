// ignore_for_file: prefer_initializing_formals
import 'package:dio/dio.dart';
import 'package:soundify/core/constants/api_endpoints.dart';
import 'package:soundify/core/network/api_exceptions.dart';
import 'package:soundify/core/storage/secure_storage_service.dart';

class ApiClient {
  final Dio _dio;
  final SecureStorageService _storage;

  ApiClient({
    required SecureStorageService storage,
    Dio? dio,
  })  : _storage = storage,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: ApiEndpoints.baseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 15),
                headers: {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                  'User-Agent': 'SoundifyApp/1.0 (Flutter; Android)',
                },
              ),
            ) {
    _setupInterceptors();
  }

  void _setupInterceptors() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        // ───── قبل از ارسال هر درخواست ─────
        onRequest: (options, handler) async {
          final token = await _storage.getAccessToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options); // ادامه بده، درخواست رو بفرست
        },

        // ───── وقتی پاسخ خطا داشت ─────
        onError: (DioException error, handler) async {
          // فقط 401 (توکن منقضی) رو خاص مدیریت می‌کنیم
          if (error.response?.statusCode == 401) {
            final refreshed = await _tryRefreshToken();
            if (refreshed) {
              // توکن جدید گرفتیم — درخواست اصلی رو دوباره بفرست
              final retryResponse = await _retry(error.requestOptions);
              return handler.resolve(retryResponse);
            }
          }
          // بقیه خطاها رو به ApiException تبدیل و پرتاب کن
          return handler.reject(
            DioException(
              requestOptions: error.requestOptions,
              error: ApiException.fromDioException(error),
              type: error.type,
              response: error.response,
            ),
          );
        },
      ),
    );
  }

  /// تلاش برای گرفتن Access Token جدید با Refresh Token
  Future<bool> _tryRefreshToken() async {
    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken == null) return false;

      final response = await _dio.post(
        ApiEndpoints.tokenRefresh,
        data: {'refresh': refreshToken},
        options: Options(headers: {'Authorization': null}), // بدون توکن قدیمی
      );

      final newAccessToken = response.data['access'] as String?;
      if (newAccessToken == null) return false;

      await _storage.saveTokens(
        accessToken: newAccessToken,
        refreshToken: refreshToken, // refresh token تغییر نمی‌کند
      );
      return true;
    } catch (_) {
      await _storage.clearTokens(); // توکن‌ها خراب‌اند — پاکشان کن
      return false;
    }
  }

  /// تکرار درخواست اصلی با توکن جدید
  Future<Response> _retry(RequestOptions requestOptions) {
    return _dio.request(
      requestOptions.path,
      data: requestOptions.data,
      queryParameters: requestOptions.queryParameters,
      options: Options(method: requestOptions.method),
    );
  }

  // ───── متدهای عمومی HTTP ─────

  /// اجرای امن هر درخواست و تبدیل خودکار خطاهای Dio به ApiException
  Future<Response<T>> _request<T>(Future<Response<T>> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      if (e.error is ApiException) {
        throw e.error as ApiException;
      }
      throw ApiException.fromDioException(e);
    }
  }

  /// درخواست GET برای دریافت اطلاعات (مثل لیست آهنگ‌ها یا پلی‌لیست‌ها)
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _request(
      () => _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      ),
    );
  }

  /// درخواست POST برای ارسال اطلاعات جدید (مثل لاگین، ثبت‌نام، ایجاد پلی‌لیست)
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _request(
      () => _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      ),
    );
  }

  /// درخواست PUT برای به‌روزرسانی اطلاعات (مثل تغییر نام پلی‌لیست یا پروفایل)
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _request(
      () => _dio.put<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      ),
    );
  }

  /// درخواست DELETE برای حذف داده‌ها (مثل حذف پلی‌لیست یا آهنگ از پلی‌لیست)
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _request(
      () => _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      ),
    );
  }
}
