import 'dart:convert';

import 'package:boundingbox/api/models/request/refresh_request.dart';
import 'package:boundingbox/app/navigation_service.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/exceptions/api_response_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';

import 'models/response/login_response.dart';

class ApiCore {
  static final ApiCore _instance = ApiCore._internal();
  factory ApiCore() => _instance;
  ApiCore._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: backendUrl + apiUrl,
        connectTimeout: const Duration(seconds: 120),
        receiveTimeout: const Duration(seconds: 120),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (await isToken()) {
            final token = await getToken(key: _accessTokenKey);
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        // If unauthorized then try to refresh JWT token
        onError: (e, handler) async {
          final request = e.requestOptions;
          if (request.extra['retried'] == true) {
            handler.next(e);
          }
          if (e.response?.statusCode == 401) {
            try {
              request.extra['retried'] = true;
              await refresh();
              final response = await _dio.fetch(request);
              handler.resolve(response);
            } catch (e) {
              // If refresh unsuccessful then reroute to login screen
              final context = NavigationService.navigatorKey.currentContext;
              if (context != null && context.mounted) {
                context.go('/login');
              }
            }
          }

          handler.next(e);
        },
      ),
    );
  }

  late final Dio _dio;

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _accessTokenKey = 'jwt_access_token';
  static const String _refreshTokenKey = 'jwt_refresh_token';

  Future<bool> isToken() async {
    final token = await getToken(key: _refreshTokenKey);
    return !(token == null || token.isEmpty);
  }

  Future<void> saveToken({required String key, required String token}) async {
    await _storage.write(key: key, value: token);
  }

  Future<String?> getToken({required String key}) async {
    return await _storage.read(key: key);
  }

  Future<void> removeToken({required String key}) async {
    await _storage.delete(key: key);
  }

  Future<void> saveAccessToken(String token) async =>
      await saveToken(key: _accessTokenKey, token: token);
  Future<void> saveRefreshToken(String token) async =>
      await saveToken(key: _refreshTokenKey, token: token);
  Future<String?> getRefreshToken() async =>
      await getToken(key: _refreshTokenKey);
  Future<String?> getAccessToken() async =>
      await getToken(key: _accessTokenKey);

  Future<bool> isAdmin() async {
    final token = await getAccessToken();
    if (token == null) return false;

    final parts = token.split('.');
    if (parts.length != 3) return false;

    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map<String, dynamic>) return false;
      final roles = [
        payload['role'],
        payload['roles'],
        payload['http://schemas.microsoft.com/ws/2008/06/identity/claims/role'],
      ];
      return roles.any((value) {
        if (value is String) return value.toUpperCase() == 'ADMIN';
        if (value is List) {
          return value.any(
            (role) => role is String && role.toUpperCase() == 'ADMIN',
          );
        }
        return false;
      });
    } on FormatException {
      return false;
    }
  }

  Future<void> removeTokens() async {
    await removeToken(key: _accessTokenKey);
    await removeToken(key: _refreshTokenKey);
  }

  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.get(
        path,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse) {
        rethrow;
      }
      throw ApiResponseException('Błąd połączenia z serwerem');
    }
  }

  Future<Response> post(
    String path, {
    Map<String, dynamic>? queryParameters,
    dynamic data,
  }) async {
    try {
      return await _dio.post(
        path,
        queryParameters: queryParameters,
        data: data,
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse) {
        rethrow;
      }
      throw ApiResponseException('Błąd połączenia z serwerem.');
    }
  }

  Future<Response> patch(
    String path, {
    Map<String, dynamic>? queryParameters,
    dynamic data,
  }) async {
    try {
      return await _dio.patch(
        path,
        queryParameters: queryParameters,
        data: data,
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse) {
        rethrow;
      }
      throw ApiResponseException('Błąd połączenia z serwerem');
    }
  }

  Future<Response> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
    dynamic data,
  }) async {
    try {
      return await _dio.delete(
        path,
        queryParameters: queryParameters,
        data: data,
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse) {
        rethrow;
      }
      throw ApiResponseException('Błąd połączenia z serwerem');
    }
  }

  Future<void> refresh() async {
    try {
      final token = await getToken(key: _refreshTokenKey);
      if (token == null || token.isEmpty) {
        throw Exception('Brak tokenu.');
      }

      final request = RefreshRequest(refreshToken: token);
      final response = await post('/account/refresh', data: request);
      final tokenResponse = LoginResponse.fromJson(response.data);
      await saveAccessToken(tokenResponse.accessToken);
      await saveRefreshToken(tokenResponse.refreshToken);
      return;
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 400:
          {
            throw ApiResponseException('Błędne żądanie odświeżenia tokenu.');
          }
        case 401:
          {
            throw ApiResponseException('Nieuprawnione działanie.');
          }
        case 403:
          {
            throw ApiResponseException('Token wygasł.');
          }
      }
    } catch (e) {
      // If error occurred then clear user tokens
      await removeToken(key: _accessTokenKey);
      await removeToken(key: _refreshTokenKey);
      rethrow;
    }
  }
}
