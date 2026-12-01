import 'dart:convert';

import 'package:boundingbox/api/api_core.dart';
import 'package:boundingbox/exceptions/api_response_exception.dart';
import 'package:boundingbox/models/admin_data.dart';
import 'package:dio/dio.dart';

class ApiAdmin {
  static ApiAdmin? mockInstance;

  factory ApiAdmin() => mockInstance ?? ApiAdmin._internal();
  ApiAdmin._internal();

  final ApiCore _api = ApiCore();

  Future<AdminUserPage> getUsers({
    required int page,
    int pageSize = 20,
    String sorting = 'USERNAME',
    bool sortingDescending = false,
    String? searchUsername,
    String? email,
    String? state,
    DateTime? createdFrom,
    DateTime? createdTo,
  }) async {
    try {
      final response = await _api.get(
        '/admin/users',
        queryParameters: _withoutNullValues({
          'page': page,
          'pageSize': pageSize,
          'sorting': sorting,
          'sortingDescending': sortingDescending,
          'searchUsername': searchUsername,
          'email': email,
          'state': state,
          'createdFrom': createdFrom?.toUtc().toIso8601String(),
          'createdTo': createdTo?.toUtc().toIso8601String(),
        }),
      );
      return AdminUserPage.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<AdminUser> getUser(int userId) async {
    try {
      final response = await _api.get('/admin/users/$userId');
      return AdminUser.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<void> updateUserState(int userId, String newState) async {
    try {
      await _api.patch(
        '/admin/users/$userId/state',
        data: {'newState': newState},
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<AdminMediaPage> getMedia({
    required int page,
    int pageSize = 20,
    String sorting = 'TITLE',
    bool sortingDescending = false,
    String? searchTitle,
    String? searchUsername,
    double? latitude,
    double? longitude,
    double radiusKm = 5,
    DateTime? recordedFrom,
    DateTime? recordedTo,
  }) async {
    try {
      final response = await _api.get(
        '/admin/media',
        queryParameters: _withoutNullValues({
          'page': page,
          'pageSize': pageSize,
          'sorting': sorting,
          'sortingDescending': sortingDescending,
          'searchTitle': searchTitle,
          'searchUsername': searchUsername,
          'latitude': latitude,
          'longitude': longitude,
          'radiusKm': radiusKm,
          'recordedFrom': recordedFrom?.toUtc().toIso8601String(),
          'recordedTo': recordedTo?.toUtc().toIso8601String(),
        }),
      );
      return AdminMediaPage.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<AdminMedia> getMediaById(int mediaId) async {
    try {
      final response = await _api.get('/admin/media/$mediaId');
      return AdminMedia.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<void> deleteMedia(int mediaId) async {
    try {
      await _api.delete('/admin/media/$mediaId');
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  Future<AdminStatsExport> getStats() async {
    try {
      final response = await _api.get('/admin/stats');
      final data = Map<String, dynamic>.from(response.data as Map);
      final fileUrl = data['statsFileUrl'] as String;
      final uri = Uri.parse(fileUrl);
      if (uri.scheme != 'https' && uri.scheme != 'http') {
        throw const FormatException('Nieprawidłowy adres eksportu statystyk.');
      }

      final Response<String> csvResponse;
      try {
        csvResponse = await Dio().get<String>(
          fileUrl,
          options: Options(responseType: ResponseType.plain),
        );
      } on DioException catch (error) {
        final statusCode = error.response?.statusCode;
        throw ApiResponseException(
          statusCode == null
              ? 'Nie udało się pobrać pliku CSV ze statystykami.'
              : 'Nie udało się pobrać pliku CSV ze statystykami '
                    '(HTTP $statusCode).',
        );
      }
      return AdminStatsExport(
        fileUrl: fileUrl,
        values: _parseCsv(csvResponse.data ?? ''),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    } on FormatException catch (error) {
      throw ApiResponseException(error.message);
    }
  }

  static Map<String, String> _parseCsv(String csv) {
    final lines = const LineSplitter().convert(csv);
    final values = <String, String>{};
    for (final line in lines.skip(1)) {
      if (line.isEmpty) continue;
      final separator = line.indexOf(',');
      if (separator <= 0) {
        throw const FormatException('Nieprawidłowy plik CSV ze statystykami.');
      }
      values[line.substring(0, separator)] = line.substring(separator + 1);
    }
    if (values.isEmpty) {
      throw const FormatException('Plik CSV ze statystykami jest pusty.');
    }
    return values;
  }

  static Map<String, dynamic> _withoutNullValues(Map<String, dynamic> values) =>
      {
        for (final entry in values.entries)
          if (entry.value != null) entry.key: entry.value,
      };

  static ApiResponseException _toApiException(DioException error) {
    final statusCode = error.response?.statusCode;
    final body = error.response?.data;
    if (body is Map && body['message'] is String) {
      return ApiResponseException(body['message'] as String);
    }
    return ApiResponseException(switch (statusCode) {
      401 => 'Sesja wygasła. Zaloguj się ponownie.',
      403 => 'Ta sekcja jest dostępna tylko dla administratora.',
      404 => 'Nie znaleziono żądanego elementu.',
      400 => 'Serwer odrzucił nieprawidłowe parametry.',
      _ => 'Nie udało się połączyć z usługą administratora.',
    });
  }
}
