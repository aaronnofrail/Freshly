import 'dart:async';

import 'package:dio/dio.dart';

import '../models/auth_models.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

typedef SessionExpiredCallback = void Function();

/// Configured Dio client with Bearer auth injection and single-flight
/// refresh-token rotation via `POST /auth/refresh`.
class FreshlyApiClient {
  FreshlyApiClient({
    required TokenStorage tokenStorage,
    String? baseUrl,
    Dio? dio,
    Dio? refreshDio,
    this.onSessionExpired,
  })  : _tokenStorage = tokenStorage,
        baseUrl = baseUrl ?? defaultBaseUrl {
    _dio = dio ??
        Dio(
          BaseOptions(
            baseUrl: this.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 25),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        );

    _refreshDio = refreshDio ??
        Dio(
          BaseOptions(
            baseUrl: this.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        );

    _dio.interceptors.add(_AuthInterceptor(
      tokenStorage: _tokenStorage,
      dio: _dio,
      refreshDio: _refreshDio,
      onSessionExpired: onSessionExpired,
    ));
  }

  static const String defaultBaseUrl = String.fromEnvironment(
    'FRESHLY_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );

  final TokenStorage _tokenStorage;
  final String baseUrl;
  final SessionExpiredCallback? onSessionExpired;
  late final Dio _dio;
  late final Dio _refreshDio;

  Dio get dio => _dio;

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<Response<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.patch<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<Response<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor({
    required this.tokenStorage,
    required this.dio,
    required this.refreshDio,
    this.onSessionExpired,
  });

  final TokenStorage tokenStorage;
  final Dio dio;
  final Dio refreshDio;
  final SessionExpiredCallback? onSessionExpired;

  static const _retryExtraKey = '_freshly_auth_retried';

  Completer<String?>? _refreshCompleter;

  static const Set<String> _publicPaths = {
    '/healthz',
    '/readyz',
    '/auth/register',
    '/auth/login',
    '/auth/google',
    '/auth/refresh',
    '/auth/verify-email',
    '/auth/forgot-password',
    '/auth/reset-password',
  };

  bool _isPublicPath(String path) {
    final normalized = path.split('?').first;
    return _publicPaths.contains(normalized);
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isPublicPath(options.path)) {
      final token = await tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final requestOptions = err.requestOptions;
    final alreadyRetried = requestOptions.extra[_retryExtraKey] == true;

    if (statusCode != 401 ||
        alreadyRetried ||
        _isPublicPath(requestOptions.path)) {
      handler.next(err);
      return;
    }

    final newAccessToken = await _refreshTokenSingleFlight();
    if (newAccessToken == null || newAccessToken.isEmpty) {
      handler.next(err);
      return;
    }

    requestOptions.headers['Authorization'] = 'Bearer $newAccessToken';
    requestOptions.extra[_retryExtraKey] = true;

    try {
      final retryResponse = await dio.fetch<dynamic>(requestOptions);
      handler.resolve(retryResponse);
    } on DioException catch (retryErr) {
      handler.next(retryErr);
    }
  }

  Future<String?> _refreshTokenSingleFlight() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    final completer = Completer<String?>();
    _refreshCompleter = completer;

    try {
      final refreshToken = await tokenStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await tokenStorage.clearSession();
        onSessionExpired?.call();
        completer.complete(null);
        return null;
      }

      final response = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      final body = response.data;
      final data = body?['data'] as Map<String, dynamic>?;
      if (data == null) {
        await tokenStorage.clearSession();
        onSessionExpired?.call();
        completer.complete(null);
        return null;
      }

      final auth = AuthResponse.fromJson(data);
      await tokenStorage.saveTokens(
        accessToken: auth.accessToken,
        refreshToken: auth.refreshToken,
      );
      await tokenStorage.saveCachedUser(auth.user);
      completer.complete(auth.accessToken);
      return auth.accessToken;
    } catch (_) {
      await tokenStorage.clearSession();
      onSessionExpired?.call();
      completer.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }
}
