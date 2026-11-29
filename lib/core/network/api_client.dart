import 'package:dio/dio.dart';
import '../constants/api_endpoints.dart';
import '../storage/secure_storage_service.dart';
import 'api_exceptions.dart';

class ApiClient {
  static const Map<String, String> defaultHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'User-Agent': 'SoundifyApp/1.0 (Flutter; Android)',
  };

  late final Dio dio;
  final Dio? _refreshDio;
  final SecureStorageService secureStorageService;
  void Function()? onSessionExpired;

  ApiClient({
    required this.secureStorageService,
    this.onSessionExpired,
    Dio? dioInstance,
    Dio? refreshDioInstance,
  }) : _refreshDio = refreshDioInstance {
    dio = dioInstance ??
        Dio(
          BaseOptions(
            baseUrl: ApiEndpoints.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            headers: Map<String, dynamic>.from(defaultHeaders),
          ),
        );

    dio.interceptors.add(
      QueuedInterceptorsWrapper(
        onRequest: (options, handler) async {
          if (!options.headers.containsKey('Authorization')) {
            final token = await secureStorageService.getAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          final path = error.requestOptions.path;
          final isAuthEndpoint = path.contains('/auth/login') ||
              path.contains('/auth/token/refresh') ||
              path.contains('/auth/register') ||
              path.contains('/auth/otp/') ||
              path.contains('/auth/password/');

          if (error.response?.statusCode == 401 && !isAuthEndpoint) {
            final refreshToken = await secureStorageService.getRefreshToken();
            if (refreshToken != null && refreshToken.isNotEmpty) {
              try {
                final refreshClient = _refreshDio ??
                    Dio(
                      BaseOptions(
                        baseUrl: ApiEndpoints.baseUrl,
                        connectTimeout: const Duration(seconds: 15),
                        receiveTimeout: const Duration(seconds: 15),
                        headers: Map<String, dynamic>.from(defaultHeaders),
                      ),
                    );

                final response = await refreshClient.post(
                  ApiEndpoints.tokenRefresh,
                  data: {'refresh': refreshToken},
                );

                if (response.statusCode == 200 && response.data is Map) {
                  final data = response.data as Map;
                  final newAccess = data['access'] as String?;
                  final newRefresh = data['refresh'] as String? ?? refreshToken;

                  if (newAccess != null && newAccess.isNotEmpty) {
                    await secureStorageService.saveTokens(
                      access: newAccess,
                      refresh: newRefresh,
                    );

                    final requestOptions = error.requestOptions;
                    requestOptions.headers['Authorization'] = 'Bearer $newAccess';

                    final retryResponse = await dio.fetch(requestOptions);
                    return handler.resolve(retryResponse);
                  }
                }
              } catch (_) {
                await secureStorageService.clearTokens();
                onSessionExpired?.call();
              }
            } else {
              await secureStorageService.clearTokens();
              onSessionExpired?.call();
            }
          }

          return handler.reject(error);
        },
      ),
    );
  }

  Future<Response<T>> _execute<T>(Future<Response<T>> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // --- Convenience HTTP Methods ---
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _execute(
      () => dio.get(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      ),
    );
  }

  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _execute(
      () => dio.post(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      ),
    );
  }

  Future<Response> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _execute(
      () => dio.patch(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      ),
    );
  }

  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _execute(
      () => dio.delete(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      ),
    );
  }
}
