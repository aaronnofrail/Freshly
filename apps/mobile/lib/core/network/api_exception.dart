import 'package:dio/dio.dart';

import '../models/auth_models.dart';

/// Typed API exception aligned with `ErrorResponse` in `openapi.yaml`.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details = const [],
    this.isNetworkError = false,
  });

  final String code;
  final String message;
  final int? statusCode;
  final List<ApiErrorDetail> details;
  final bool isNetworkError;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isValidation => statusCode == 422 || statusCode == 400;

  factory ApiException.fromDioException(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      return const ApiException(
        code: 'NETWORK_UNAVAILABLE',
        message:
            'Unable to reach Freshly servers. Your cached data remains available.',
        isNetworkError: true,
      );
    }

    final response = error.response;
    final statusCode = response?.statusCode;
    final data = response?.data;

    if (data is Map<String, dynamic> && data['error'] is Map<String, dynamic>) {
      final errObj = data['error'] as Map<String, dynamic>;
      final rawDetails = errObj['details'];
      return ApiException(
        code: errObj['code'] as String? ?? 'API_ERROR',
        message: errObj['message'] as String? ??
            'The server returned an unexpected error.',
        statusCode: statusCode,
        details: rawDetails is List
            ? rawDetails
                .whereType<Map<String, dynamic>>()
                .map(ApiErrorDetail.fromJson)
                .toList()
            : const [],
      );
    }

    return ApiException(
      code: 'HTTP_${statusCode ?? 'ERROR'}',
      message: error.message ?? 'Unexpected request error.',
      statusCode: statusCode,
    );
  }

  @override
  String toString() => 'ApiException($code, status=$statusCode): $message';
}
